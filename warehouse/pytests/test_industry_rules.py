"""Text slice I task I1: the loader's industry_heading and industry_member rule kinds (loader version 16), the industry rule
file and its generator.

An industry_heading rule says, for one fund between two dates, which printed heading level carries the industry and which
texts at that level are not industries (each with its kind). An industry_member rule says that a tagged industry member names a
printed industry by another word. The loader refuses unknown or missing keys, keys that are not page keys, unsorted or
repeated not_industry entries, an unknown kind, a member not written prefix:LocalName, a missing valid_from, and two rules in
force at once that decide the same thing (two industry_heading rules of one fund; two industry_member rules of one fund and
member). How a heading is read through the rule is tested in dbt (unit test int_industry_heading_match_cases).
"""
import json
import subprocess
import sys
from pathlib import Path

import pytest

from readings_loader import LOADER_VERSION, LoadError
from readings_loader.wrappers import flatten

WAREHOUSE = Path(__file__).resolve().parent.parent
CIK = "0000000001"
JV = {"key": "investmentsinjointventures", "kind": "joint_venture", "text_printed": "Investments in Joint Ventures"}
SF = {"key": "structuredfinance", "kind": "structured_finance", "text_printed": "Structured Finance"}


def _heading(level=0, not_industry=None, valid_from="2023-03-31", valid_to="", **param):
    p = {"level": level, "not_industry": [JV] if not_industry is None else not_industry, "note": ""}
    p.update(param)
    out = {"target": "industry_heading", "action": "industry_heading", "evidence": "made up", "parameter": p}
    if valid_from:
        out["valid_from"] = valid_from
    if valid_to:
        out["valid_to"] = valid_to
    return out


def _member(member="us-gaap:HealthcareSectorMember", valid_from="2023-03-31", valid_to="", **param):
    p = {"member": member, "industry_key": "healthcareservices", "industry_printed": "Health Care Services", "note": ""}
    p.update(param)
    out = {"target": "industry_member", "action": "industry_member", "evidence": "made up", "parameter": p}
    if valid_from:
        out["valid_from"] = valid_from
    if valid_to:
        out["valid_to"] = valid_to
    return out


def _load(*rules):
    return flatten(CIK, {"reading_rules": list(rules)})[0]


def test_the_loader_version_is_16_or_later():
    assert int(LOADER_VERSION) >= 16


@pytest.mark.parametrize("rule", [
    _heading(),
    _heading(level=1, not_industry=[]),
    _heading(not_industry=[JV, SF], valid_to="2025-09-30"),
    _member(),
    _member("arcc:A760203N.B.LTD.Member", valid_to="2024-12-31"),
])
def test_each_kind_loads_with_canonical_parameter_and_stated_dates(rule):
    rows = _load(rule)
    assert len(rows) == 1
    row = rows[0]
    assert row["target"] == row["action"] == rule["target"]
    assert row["validity_basis"] == "stated"
    param = json.loads(row["parameter"])
    assert row["parameter"] == json.dumps(param, sort_keys=True, separators=(",", ":"))


def test_the_rule_id_does_not_depend_on_key_order():
    a = _load(_heading())[0]["rule_id"]
    r = _heading()
    r["parameter"] = dict(reversed(list(r["parameter"].items())))
    assert _load(r)[0]["rule_id"] == a


def _with(rule, **changes):
    out = json.loads(json.dumps(rule))
    out["parameter"].update(changes)
    return out


def _without(rule, key):
    out = json.loads(json.dumps(rule))
    del out["parameter"][key]
    return out


@pytest.mark.parametrize("bad", [
    _with(_heading(), extra=1),                                                   # an extra key
    _without(_heading(), "note"),                                                 # a missing key
    _without(_heading(), "not_industry"),                                         # no list (an empty list is required)
    _heading(level=-1),                                                           # a negative level
    _heading(level="0"),                                                          # level not an integer
    _heading(level=True),                                                         # a boolean is not a level
    _heading(not_industry=[SF, JV]),                                              # not sorted by key
    _heading(not_industry=[JV, JV]),                                              # a key twice
    _heading(not_industry=[{**JV, "kind": "fund"}]),                              # not a kind
    _heading(not_industry=[{**JV, "key": "Investments in Joint Ventures"}]),      # not a page key (case, space)
    _heading(not_industry=[{**JV, "text_printed": ""}]),                          # no printed spelling
    _heading(not_industry=[{**JV, "text_printed": " Joint Ventures"}]),           # outer space
    _heading(not_industry=[{"key": JV["key"], "kind": JV["kind"]}]),              # an entry key missing
    _heading(not_industry={"investmentsinjointventures": "joint_venture"}),       # not a list
    _heading(valid_from=""),                                                      # no valid_from
    _heading(valid_from="2025-03-31", valid_to="2024-12-31"),                     # ends before it starts
    _heading(valid_from="31/03/2023"),                                            # not a date
    dict(_heading(), label="x"),                                                  # a selector
    {**_heading(), "action": "industry_member"},                                  # action and target differ
    _with(_member(), extra=1),                                                    # an extra key
    _without(_member(), "industry_printed"),                                      # a missing key
    _member("HealthcareSectorMember"),                                            # no prefix
    _member("us-gaap:Healthcare Sector Member"),                                  # not a qname
    _with(_member(), industry_key="Health Care Services"),                         # not a page key
    _with(_member(), industry_printed=""),                                        # no printed spelling
    _member(valid_from=""),                                                       # no valid_from
    {**_member(), "parameter": "{not json"},                                      # not an object
])
def test_refusals(bad):
    with pytest.raises(LoadError):
        _load(bad)


@pytest.mark.parametrize("pair", [
    (_heading(), _heading(level=1)),                                                     # two open rules of one fund
    (_heading(valid_to="2024-12-31"), _heading(valid_from="2024-12-31")),               # one shared quarter
    (_heading(valid_from="2022-09-30", valid_to="2023-12-31"), _heading(valid_from="2023-06-30", valid_to="2023-09-30")),
    (_member(), _member(industry_key="healthcareproviders", industry_printed="Health Care Providers")),
    (_member(valid_to="2024-12-31"), _member(valid_from="2024-12-31")),
])
def test_two_rules_deciding_the_same_thing_are_refused(pair):
    with pytest.raises(LoadError):
        _load(*pair)


def test_rules_that_decide_different_things_or_dates_load():
    rows = _load(_heading(valid_to="2024-09-30"), _heading(not_industry=[], valid_from="2024-12-31"),
                 _member(valid_to="2024-09-30"),
                 _member(valid_from="2024-12-31", industry_key="healthcareproviders", industry_printed="Health Care Providers"),
                 _member("us-gaap:InsuranceSectorMember", industry_key="lifeinsurance", industry_printed="Life Insurance"))
    assert len(rows) == 5


def test_a_rule_of_one_fund_does_not_conflict_with_another_funds():
    # overlap is checked within one wrapper (one fund) only
    assert len(flatten("0000000001", {"reading_rules": [_heading()]})[0]) == 1
    assert len(flatten("0000000002", {"reading_rules": [_heading()]})[0]) == 1


def test_the_generator_check_passes():
    result = subprocess.run([sys.executable, str(WAREHOUSE / "scripts" / "text" / "industry_rules_to_wrappers.py"), "--check"],
                            cwd=WAREHOUSE, capture_output=True, text=True)
    assert result.returncode == 0, result.stdout + result.stderr


def _rule_file():
    return json.loads((WAREHOUSE / "scripts" / "text" / "industry_rules.json").read_text(encoding="utf-8"))


def test_every_fund_with_a_wrapper_copy_has_an_industry_heading_rule():
    funds = {p.stem for p in (WAREHOUSE / "wrappers").glob("[0-9]*.json")}
    assert funds
    assert {r["cik"] for r in _rule_file() if r["kind"] == "industry_heading"} == funds


def test_the_rule_file_and_the_wrappers_agree():
    from_file = sorted((r["cik"], r["kind"], json.dumps(r["parameter"], sort_keys=True), r["valid_from"], r["valid_to"])
                       for r in _rule_file())
    from_wrappers = []
    for path in sorted((WAREHOUSE / "wrappers").glob("[0-9]*.json")):
        for e in json.loads(path.read_text(encoding="utf-8")).get("reading_rules", []):
            if e.get("target") not in ("industry_heading", "industry_member"):
                continue
            assert e["evidence"].strip()
            from_wrappers.append((path.stem, e["target"], json.dumps(e["parameter"], sort_keys=True),
                                  e.get("valid_from", ""), e.get("valid_to", "")))
    assert from_file == sorted(from_wrappers)


# Text slice I task I2: the positions placed after corrections are read through the SAME definitions as the page read (pattern of
# L11 part B): macro position_heading (the body of int_position_heading) and macro industry_heading_read (the body of
# int_industry_heading_match). Neither model holds the heading or rule logic itself. And the industry read models carry no
# int_text_ prefix: they sit on the corrected side (controller ruling 2026-12-07, slice C ruling 17 precedent).
def _code(model):
    text = next((WAREHOUSE / "models" / "intermediate").rglob(f"{model}.sql")).read_text(encoding="utf-8")
    return "\n".join(line for line in text.splitlines() if not line.lstrip().startswith("--"))


def test_industry_corrected_page_reads_through_the_page_macros():
    for model in ("int_position_heading", "int_industry_corrected_page"):
        code = _code(model)
        assert "position_heading(" in code, model
        assert "asof join" not in code, model
    for model in ("int_industry_heading_match", "int_industry_corrected_page"):
        code = _code(model)
        assert "industry_heading_read(" in code, model
        assert "int_industry_heading_not_industry" not in code and "rules_in_force" not in code, model


def test_industry_read_models_are_not_named_as_read_side_models():
    names = {p.stem for p in (WAREHOUSE / "models").rglob("*.sql")}
    assert {"int_industry_read", "int_industry_held", "int_industry_finding", "int_industry_corrected_page"} <= names
    assert not any(n.startswith("int_text_industry") for n in names)
    # false-positive guard: the code check sees logic held in a model (a model that copied the asof join would fail)
    assert "asof join" in (WAREHOUSE / "macros" / "position_heading.sql").read_text(encoding="utf-8")
