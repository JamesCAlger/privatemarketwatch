"""Text slice C task C3: the loader's class_text rule kind (loader version 14), the vocabulary CSV and its generator.

A class_text rule maps one printed text of one fund (an instrument text or a heading text, exact key) to the three class fields,
values from the global seeds class_category, class_lien, class_type. The loader refuses anything outside the lists, a lien on a
category that takes none, a condition on a heading rule, and two rules of one text that overlap in dates and condition.
"""
import csv
import json
import subprocess
import sys
from pathlib import Path

import pytest

from readings_loader import LoadError
from readings_loader.wrappers import flatten

WAREHOUSE = Path(__file__).resolve().parent.parent
CIK = "0000000001"
SF = ["structured_debt", "structured_equity", "structured_unspecified"]


def _rule(text="first lien term loan", source="instrument_text", category="loan", lien="first_lien", itype="term_loan",
          under=None, no_class=False, note="", **extra):
    out = {"target": "class_text", "action": "class_text", "evidence": "made up",
           "parameter": {"source": source, "text": text, "text_printed": text.title(), "category": category, "lien": lien,
                         "instrument_type": itype, "under_category": under or [], "states_no_class": no_class,
                         "unsure_other": "", "note": note}}
    out.update(extra)
    return out


def _load(*rules):
    return flatten(CIK, {"reading_rules": list(rules)})[0]


def test_a_class_text_rule_loads_with_canonical_parameter():
    rows = _load(_rule())
    assert len(rows) == 1
    row = rows[0]
    assert (row["target"], row["action"], row["valid_from"], row["valid_to"], row["validity_basis"]) == (
        "class_text", "class_text", "", "", "assumed_all_quarters")
    param = json.loads(row["parameter"])
    assert param["category"] == "loan" and param["under_category"] == []
    assert row["parameter"] == json.dumps(param, sort_keys=True, separators=(",", ":"))


def test_the_rule_id_does_not_depend_on_key_order():
    a = _load(_rule())[0]["rule_id"]
    r = _rule()
    r["parameter"] = dict(reversed(list(r["parameter"].items())))
    assert _load(r)[0]["rule_id"] == a


def test_states_no_class_heading_and_issuer_kind_only_heading_load():
    issuer = _rule("investmentfundsandvehicles", "heading", "", "", "")
    issuer["parameter"]["issuer_kind"] = "fund_vehicle"
    jv = _rule("investmentsinjointventures", "heading", "fund_interest", "", "")
    jv["parameter"]["issuer_kind"] = "fund_vehicle"
    rows = _load(_rule("capitalmarkets", "heading", "", "", "", no_class=True, note="an industry"), issuer, jv,
                 _rule("firstlien", "heading", "debt_unspecified", "first_lien", ""))
    assert len(rows) == 4
    assert json.loads(rows[1]["parameter"])["issuer_kind"] == "fund_vehicle"


def _with_param(base, **changes):
    out = json.loads(json.dumps(base))
    out["parameter"].update(changes)
    return out


def _string_parameter():
    out = _rule()
    out["parameter"] = "{not json"
    return out



def test_disjoint_conditions_and_dated_rules_load():
    rows = _load(_rule("class e", category="", lien="", itype="clo_tranche", under=["structured_debt"]),
                 _rule("class e", category="", lien="", itype="clo_tranche", under=["structured_equity"]),
                 _rule("units", category="equity_unspecified", lien="", itype="units", valid_to="2024-12-31"),
                 _rule("units", category="", lien="", itype="units", valid_from="2025-03-31", under=SF))
    assert len(rows) == 4


@pytest.mark.parametrize("bad", [
    _rule(category="loans"),                                              # not a value of class_category
    _rule(lien="first"),                                                  # not a value of class_lien
    _rule(itype="term"),                                                  # not a value of class_type
    _rule(category="common_equity", lien="first_lien", itype="shares"),   # a lien on equity
    _rule(category="structured_debt", lien="second_lien", itype=""),      # structured takes no lien
    _rule(under=["structured"]),                                          # condition value not a category
    _rule(under=["structured_equity", "structured_debt"]),                # condition not sorted
    _rule("firstliendebt", "heading", "debt_unspecified", "first_lien", "", under=["structured_debt"]),  # condition on a heading
    _rule("class i", category="", lien="", itype="", no_class=True),      # states_no_class needs a note
    _rule("class i", category="equity_unspecified", lien="", itype="", no_class=True, note="x"),  # states_no_class with a value
    _rule("class i", category="", lien="", itype=""),                     # states nothing and not states_no_class
    _rule("First Lien Term Loan"),                                        # the key is case-folded
    _rule(source="cell"),                                                 # unknown source
    dict(_rule(), label="x"),                                             # a selector
    dict(_rule(), valid_from="2025-03-31", valid_to="2024-12-31"),        # ends before it starts
    _rule("firstlien", "heading", "", "first_lien", ""),                 # a lien with no category (ruling 10), heading
    _rule("first lien", category="", lien="first_lien", itype=""),        # a lien with no category, instrument text
    _rule(under=["structured_debt", "structured_debt"]),                  # duplicate condition values
    _rule("class i", category="", lien="", itype="", no_class=True, note="x", under=["structured_debt"]),  # states_no_class with a condition
    _with_param(_rule(), states_no_class="false"),                        # states_no_class not a boolean
    _with_param(_rule(), text=""),                                        # empty text
    _with_param(_rule(), text=" first lien term loan"),                   # text with outer spaces
    _with_param(_rule(), text_printed="First lien term loan "),           # printed text with outer spaces
    _string_parameter(),                                                  # parameter that is not JSON
    _with_param(_rule(), issuer_kind="company"),                          # company is never stated (ruling 11)
    _with_param(_rule(), issuer_kind="fund"),                             # not a value of the set
    _with_param(_rule("class i", category="", lien="", itype="", no_class=True, note="x"), issuer_kind="fund_vehicle"),  # states_no_class with an issuer kind
])
def test_refusals(bad):
    with pytest.raises(LoadError):
        _load(bad)


def test_a_parameter_with_a_missing_or_extra_key_is_refused():
    r = _rule()
    del r["parameter"]["note"]
    with pytest.raises(LoadError):
        _load(r)
    r = _rule()
    r["parameter"]["grade"] = "untested"
    with pytest.raises(LoadError):
        _load(r)


@pytest.mark.parametrize("pair", [
    (_rule(), _rule(itype="")),                                                         # the same key twice
    (_rule(), _rule(under=["structured_debt"])),                                        # unconditional overlaps a condition
    (_rule(under=["structured_debt", "structured_equity"]), _rule(under=["structured_equity"])),  # conditions share a category
    (_rule(valid_to="2025-03-31"), _rule(valid_from="2025-03-31")),                     # one shared quarter
    (_rule(source="heading", text="firstliendebt", itype=""), _rule(source="heading", text="firstliendebt", itype="")),
])
def test_overlapping_rules_of_one_text_are_refused(pair):
    with pytest.raises(LoadError):
        _load(*pair)


def test_the_same_key_in_two_sources_is_two_texts():
    assert len(_load(_rule("equity", "heading", "equity_unspecified", "", ""),
                     _rule("equity", "instrument_text", "equity_unspecified", "", ""))) == 2


def test_the_generator_check_passes():
    result = subprocess.run([sys.executable, str(WAREHOUSE / "scripts" / "text" / "class_rules_to_wrappers.py"), "--check"],
                            cwd=WAREHOUSE, capture_output=True, text=True)
    assert result.returncode == 0, result.stdout + result.stderr


def test_the_csv_and_the_wrappers_agree():
    with open(WAREHOUSE / "scripts" / "text" / "class_vocabulary.csv", encoding="utf-8", newline="") as fh:
        rows = list(csv.DictReader(fh))
    from_csv = sorted((r["cik"], r["source"], r["text"], r["category"], r["lien"], r["instrument_type"], r["issuer_kind"],
                       r["under_category"],
                       r["states_no_class"] == "true", r["valid_from"], r["valid_to"]) for r in rows)
    from_wrappers = []
    for path in sorted((WAREHOUSE / "wrappers").glob("[0-9]*.json")):
        for e in json.loads(path.read_text(encoding="utf-8")).get("reading_rules", []):
            if e.get("target") != "class_text":
                continue
            p = e["parameter"]
            from_wrappers.append((path.stem, p["source"], p["text"], p["category"], p["lien"], p["instrument_type"],
                                  p.get("issuer_kind", ""),
                                  "|".join(p["under_category"]), p["states_no_class"], e.get("valid_from", ""),
                                  e.get("valid_to", "")))
    assert from_csv == sorted(from_wrappers)
    assert len(from_csv) > 400


def test_the_wrappers_load_with_their_class_rules():
    for path in sorted((WAREHOUSE / "wrappers").glob("[0-9]*.json")):
        rules = flatten(path.stem, json.loads(path.read_text(encoding="utf-8")))[0]
        assert any(r["action"] == "class_text" for r in rules)
