"""Text slice F task F2e: the loader's footnote_status rule kind (loader version 18), the drafted rule file and its generators.

A footnote_status rule says what one wording family of a fund's footnotes means between two dates: the statuses it gives (a
list, possibly empty) and whom it is about. The loader refuses unknown or missing keys, a family key that is not an md5, an
empty example, statuses that are not a sorted list of distinct codes, an unknown about or draft_source, a selector, a missing
valid_from, and two rules of one fund and family in force at once. Whether the codes exist is a dbt test against the seed
footnote_status. How a footnote is classified through the rules is in dbt (int_footnote_class).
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
sys.path.insert(0, str(WAREHOUSE / "scripts" / "text"))

import f2_draft_footnote_rules as draft  # noqa: E402

CIK = "0000000001"
KEY = "0123456789abcdef0123456789abcdef"


def _rule(valid_from="2023-03-31", valid_to="", **param):
    p = {"family_key": KEY, "example_text": "Loan was on non-accrual status as of June 30, 2026.",
         "statuses": ["nonaccrual"], "about": "position", "draft_source": "sonnet_two_runs_agree", "note": ""}
    p.update(param)
    out = {"target": "footnote_status", "action": "footnote_status", "evidence": "made up", "parameter": p}
    if valid_from:
        out["valid_from"] = valid_from
    if valid_to:
        out["valid_to"] = valid_to
    return out


def _load(*rules):
    return flatten(CIK, {"reading_rules": list(rules)})[0]


def test_the_loader_version_is_18_or_later():
    assert int(LOADER_VERSION) >= 18


def test_a_rule_loads_as_one_row_with_a_canonical_parameter():
    rows = _load(_rule())
    assert len(rows) == 1 and rows[0]["action"] == "footnote_status" and rows[0]["valid_from"] == "2023-03-31"
    assert json.loads(rows[0]["parameter"])["statuses"] == ["nonaccrual"]
    # the key order of the parameter does not change the rule id
    shuffled = _rule()
    shuffled["parameter"] = dict(reversed(list(shuffled["parameter"].items())))
    assert _load(shuffled)[0]["rule_id"] == rows[0]["rule_id"]


def test_an_empty_status_list_is_a_ruling_and_loads():
    assert len(_load(_rule(statuses=[]))) == 1


@pytest.mark.parametrize("change", [
    {"family_key": "not-a-key"}, {"family_key": KEY.upper()}, {"example_text": ""}, {"example_text": " padded "},
    {"statuses": "nonaccrual"}, {"statuses": ["pik", "nonaccrual"]}, {"statuses": ["pik", "pik"]}, {"statuses": ["Non Accrual"]},
    {"about": "company"}, {"draft_source": "guess"}, {"note": None},
])
def test_a_bad_parameter_is_refused(change):
    with pytest.raises(LoadError):
        _load(_rule(**change))


def test_missing_and_unknown_keys_are_refused():
    missing = _rule()
    del missing["parameter"]["about"]
    with pytest.raises(LoadError):
        _load(missing)
    with pytest.raises(LoadError):
        _load(_rule(extra="x"))


def test_valid_from_is_required_and_a_selector_is_refused():
    with pytest.raises(LoadError):
        _load(_rule(valid_from=""))
    with pytest.raises(LoadError):
        _load(dict(_rule(), accession="0001234567-23-000001"))


def test_two_rules_of_one_family_may_not_overlap_but_may_follow_each_other():
    with pytest.raises(LoadError):
        _load(_rule(), _rule(valid_from="2024-03-31", statuses=[]))
    assert len(_load(_rule(valid_to="2023-12-31"), _rule(valid_from="2024-03-31", statuses=[]))) == 2
    other = "f" * 32
    assert len(_load(_rule(), _rule(family_key=other))) == 2


def test_the_owner_ruling_cell_is_parsed_strictly():
    codes = ["nonaccrual", "pik"]
    assert draft.owner("statuses=none; about=general", codes) == ([], "general")
    assert draft.owner("statuses=pik+nonaccrual", codes) == (["nonaccrual", "pik"], None)
    assert draft.owner("about=issuer", codes) == (None, "issuer")
    for bad in ("statuses=lockup", "about=company", "yes", "status=pik"):
        with pytest.raises(ValueError):
            draft.owner(bad, codes)


def test_the_rule_file_is_what_the_sheet_drafts_and_the_wrappers_hold_it():
    for script in ("f2_draft_footnote_rules.py", "footnote_rules_to_wrappers.py"):
        result = subprocess.run([sys.executable, str(WAREHOUSE / "scripts" / "text" / script), "--check"],
                                cwd=WAREHOUSE, capture_output=True, text=True)
        assert result.returncode == 0, script + ": " + result.stdout + result.stderr


def test_no_rule_is_drafted_where_the_two_runs_disagree_on_a_status():
    rules = json.loads((WAREHOUSE / "scripts" / "text" / "footnote_rules.json").read_text(encoding="utf-8"))
    ruled = {(r["cik"], r["parameter"]["family_key"]) for r in rules}
    with open(WAREHOUSE / "seeds" / "footnote_status.csv", encoding="utf-8", newline="") as f:
        codes = [r["status_code"] for r in csv.DictReader(f)]
    with open(WAREHOUSE / "docs" / "f2_family_sheet.csv", encoding="utf-8", newline="") as f:
        sheet = list(csv.DictReader(f))
    open_rows = [r for r in sheet if not r["owner_ruling"].strip()
                 and any(r[c + "_proposed"] not in ("yes", "no", "") for c in codes)]
    assert not any((r["cik"], r["family_key"]) in ruled for r in open_rows)
    assert len(ruled) == len(rules) == len(sheet) - len(open_rows)
    # a row the two runs disagreed on has a rule only by an owner ruling
    by_key = {(r["cik"], r["parameter"]["family_key"]): r["parameter"]["draft_source"] for r in rules}
    split = [r for r in sheet if any(r[c + "_proposed"] not in ("yes", "no", "") for c in codes)]
    assert split and all(by_key.get((r["cik"], r["family_key"]), "owner_ruled") == "owner_ruled" for r in split)


def test_every_ruling_names_a_sheet_row_and_is_on_the_sheet():
    with open(WAREHOUSE / "docs" / "f2_family_sheet.csv", encoding="utf-8", newline="") as f:
        sheet = {r["item_id"]: r["owner_ruling"] for r in csv.DictReader(f)}
    with open(WAREHOUSE / "docs" / "f2_family_rulings.csv", encoding="utf-8", newline="") as f:
        rulings = list(csv.DictReader(f))
    assert rulings and all(sheet.get(r["item_id"]) == r["owner_ruling"] for r in rulings)
