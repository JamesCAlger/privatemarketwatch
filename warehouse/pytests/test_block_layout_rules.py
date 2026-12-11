"""Totals slice task T5: the loader's block_layout rule kind (loader version 15), the layout rule file and its generator.

A block_layout rule states one layout fact of one fund's printed schedule that decides which rows belong to a printed
total's block. It never changes an amount. Every rule names the FITTED filings it was written from
(scripts/totals/holdout_2026-11-30.csv, role fitted). The loader refuses an unknown layout, a missing or extra key, keys that
are not page keys, unsorted lists, and two rules in force at once that decide the same thing.
"""
import csv
import json
import subprocess
import sys
from pathlib import Path

import pytest

from readings_loader import LOADER_VERSION, LoadError
from readings_loader.wrappers import flatten

WAREHOUSE = Path(__file__).resolve().parent.parent
CIK = "0000000001"
FITTED = ["0000000001-26-000001"]


def _rule(layout="unlabelled_open", **param):
    base = {
        "unlabelled_open": {"kinds": ["issuer"], "opens_at": "first_column_row", "level": None},
        "label_heading": {"label_keys": ["firstliendebt-affiliated"], "opens_at": "heading", "heading_key": "firstliendebt"},
        "affiliation_in_class": {"label_keys": ["investments-affiliated"], "heading_level": 1,
                                 "affiliation_keys": ["affiliated"]},
        "other_schedule": {"label_keys": ["investments"], "heading_keys": ["debtcommitments"]},
        "line_member": {"line_label_key": "othercash", "label_keys": ["cash"]},
    }[layout]
    p = {"layout": layout, "fitted_from": FITTED, "note": "", **base}
    p.update(param)
    return {"target": "block_layout", "action": "block_layout", "evidence": "made up", "parameter": p}


def _dated(rule, valid_from="", valid_to=""):
    out = dict(rule)
    if valid_from:
        out["valid_from"] = valid_from
    if valid_to:
        out["valid_to"] = valid_to
    return out


def _load(*rules):
    return flatten(CIK, {"reading_rules": list(rules)})[0]


def test_the_loader_version_is_15_or_later():
    assert int(LOADER_VERSION) >= 15


@pytest.mark.parametrize("rule", [
    _rule(),
    _rule(kinds=["class", "industry"], opens_at="nearest_heading", level=0),
    _rule("label_heading"),
    _rule("label_heading", opens_at="schedule_start", heading_key=None),
    _rule("label_heading", opens_at="nothing", heading_key=None),
    _rule("affiliation_in_class"),
    _rule("other_schedule"),
    _rule("line_member"),
])
def test_each_layout_loads_with_canonical_parameter(rule):
    rows = _load(rule)
    assert len(rows) == 1
    row = rows[0]
    assert (row["target"], row["action"], row["validity_basis"]) == ("block_layout", "block_layout", "assumed_all_quarters")
    param = json.loads(row["parameter"])
    assert row["parameter"] == json.dumps(param, sort_keys=True, separators=(",", ":"))


def _without(rule, key):
    out = json.loads(json.dumps(rule))
    del out["parameter"][key]
    return out


@pytest.mark.parametrize("bad", [
    _rule(layout_x=1),                                                         # an extra key
    _without(_rule(), "fitted_from"),                                          # no fitted filing named
    _without(_rule(), "note"),                                                 # a missing key
    {**_rule(), "parameter": {**_rule()["parameter"], "layout": "anything"}},  # not a layout
    _rule(fitted_from=[]),                                                     # no fitted filing
    _rule(fitted_from=["not-an-accession"]),                                   # not an accession
    _rule(fitted_from=["0000000001-26-000002", "0000000001-26-000001"]),       # not sorted
    _rule(kinds=["sector"]),                                                   # not a kind
    _rule(kinds=["industry", "class"]),                                        # kinds not sorted
    _rule(kinds=[]),                                                           # no kind
    _rule(opens_at="nearest_heading", level=None),                             # nearest_heading needs a level
    _rule(opens_at="nearest_heading", level=-1),                               # a negative level
    _rule(level=0),                                                            # first_column_row takes no level
    _rule(opens_at="heading"),                                                 # not an unlabelled opening
    _rule("label_heading", heading_key=None),                                  # heading needs a heading key
    _rule("label_heading", opens_at="schedule_start"),                         # schedule_start takes no heading key
    _rule("label_heading", opens_at="somewhere", heading_key=None),            # not an opening
    _rule("label_heading", label_keys=["First Lien Debt"]),                    # not a page key (case, space)
    _rule("label_heading", label_keys=["b", "a"]),                             # label keys not sorted
    _rule("label_heading", label_keys=[]),                                     # no label key
    _rule("affiliation_in_class", heading_level="1"),                          # level not an integer
    _rule("affiliation_in_class", affiliation_keys=["Affiliated"]),            # not a page key
    _rule("other_schedule", heading_keys=["debt commitments"]),                # not a page key (space)
    _rule("line_member", line_label_key=""),                                   # empty line key
    dict(_rule(), label="x"),                                                  # a selector
    _dated(_rule(), "2025-03-31", "2024-12-31"),                               # ends before it starts
    {"target": "block_layout", "action": "class_text", "evidence": "x", "parameter": _rule()["parameter"]},  # action
])
def test_refusals(bad):
    with pytest.raises(LoadError):
        _load(bad)


@pytest.mark.parametrize("pair", [
    (_rule(), _rule(kinds=["class", "issuer"], opens_at="nearest_heading", level=0)),   # two openings of the issuer kind
    (_rule("label_heading"), _rule("affiliation_in_class", label_keys=["firstliendebt-affiliated"])),  # one label opened twice
    (_rule("label_heading"), _rule("label_heading", heading_key="other")),
    (_rule("other_schedule"), _rule("other_schedule", label_keys=["investments", "x"])),  # one label, one heading twice
    (_rule("line_member"), _rule("line_member", label_keys=["other"])),                 # one line in two rules
    (_dated(_rule(), valid_to="2025-03-31"), _dated(_rule(), valid_from="2025-03-31")),  # one shared quarter
])
def test_two_rules_deciding_the_same_thing_are_refused(pair):
    with pytest.raises(LoadError):
        _load(*pair)


def test_rules_that_decide_different_things_or_dates_load():
    rows = _load(_rule(), _rule(kinds=["industry"], opens_at="nearest_heading", level=0),
                 _rule("label_heading"), _rule("label_heading", label_keys=["x"], heading_key="y"),
                 _rule("other_schedule"), _rule("other_schedule", heading_keys=["equitycommitments"]),
                 _rule("line_member"), _rule("line_member", line_label_key="cash2"),
                 _dated(_rule("affiliation_in_class"), valid_to="2024-12-31"),
                 _dated(_rule("affiliation_in_class"), valid_from="2025-03-31"))
    assert len(rows) == 10


def test_the_generator_check_passes():
    result = subprocess.run([sys.executable, str(WAREHOUSE / "scripts" / "totals" / "layout_rules_to_wrappers.py"), "--check"],
                            cwd=WAREHOUSE, capture_output=True, text=True)
    assert result.returncode == 0, result.stdout + result.stderr


def _rule_file():
    return json.loads((WAREHOUSE / "scripts" / "totals" / "layout_rules.json").read_text(encoding="utf-8"))


def _fitted():
    with open(WAREHOUSE / "scripts" / "totals" / "holdout_2026-11-30.csv", encoding="utf-8", newline="") as fh:
        return {(r["cik"], r["accession"]) for r in csv.DictReader(fh) if r["role"] == "fitted"}


def test_every_rule_names_a_fund_a_layout_and_fitted_filings_of_that_fund_only():
    fitted = _fitted()
    rules = _rule_file()
    assert rules
    for r in rules:
        p = r["parameter"]
        assert (WAREHOUSE / "wrappers" / f"{r['cik']}.json").exists(), r
        assert p["layout"] in ("unlabelled_open", "label_heading", "affiliation_in_class", "other_schedule", "line_member")
        assert p["fitted_from"], r
        for accession in p["fitted_from"]:
            assert (r["cik"], accession) in fitted, f"{accession} is not a fitted filing of {r['cik']}"


def test_the_rule_file_and_the_wrappers_agree():
    from_file = sorted((r["cik"], json.dumps(r["parameter"], sort_keys=True), r["valid_from"], r["valid_to"])
                       for r in _rule_file())
    from_wrappers = []
    for path in sorted((WAREHOUSE / "wrappers").glob("[0-9]*.json")):
        for e in json.loads(path.read_text(encoding="utf-8")).get("reading_rules", []):
            if e.get("target") != "block_layout":
                continue
            assert e["evidence"].strip()
            from_wrappers.append((path.stem, json.dumps(e["parameter"], sort_keys=True), e.get("valid_from", ""),
                                  e.get("valid_to", "")))
    assert from_file == sorted(from_wrappers)
