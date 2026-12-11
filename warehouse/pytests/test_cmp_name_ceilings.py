"""Text slice L task L9 (fix round 1): dbt_project.yml var cmp_name_max records, for every fund, field and cause of the closed list
(zero included), the number of rows of cmp_name. The two generic tests (baseline_cmp_name_above: error above the number;
baseline_cmp_name_moved: warning on any difference) read it. A fund or a cause missing from it would be counted nowhere, so this check
reads the var against the closed list of the model's own accepted values (plus empty_in_production, the result with no cause).
"""
from pathlib import Path

import yaml

WAREHOUSE = Path(__file__).resolve().parent.parent
PROJECT = WAREHOUSE / "dbt_project.yml"
MODEL_YML = WAREHOUSE / "models" / "intermediate" / "compare" / "_cmp_name.yml"
FIELDS = {"issuer", "instrument_text"}


def load(path):
    with open(path, encoding="utf-8") as fh:
        return yaml.safe_load(fh)


def closed_list(models_yml):
    """The accepted causes of cmp_name plus the result without a cause."""
    for model in models_yml["models"]:
        if model["name"] != "cmp_name":
            continue
        for column in model["columns"]:
            if column["name"] == "cause":
                values = column["data_tests"][0]["accepted_values"]["arguments"]["values"]
                return set(values) | {"empty_in_production"}
    raise AssertionError("cmp_name cause column not found")


def problems(var, causes):
    """Funds, fields or causes missing from, or extra in, the var; and a number that is not a non-negative integer."""
    out = []
    if not var:
        return ["no funds in cmp_name_max"]
    for cik, fields in var.items():
        if set(fields) != FIELDS:
            out.append(f"{cik}: fields {sorted(fields)}")
        for field, keys in fields.items():
            if set(keys) != causes:
                out.append(f"{cik} {field}: missing {sorted(causes - set(keys))} extra {sorted(set(keys) - causes)}")
            for key, n in keys.items():
                if not isinstance(n, int) or n < 0:
                    out.append(f"{cik} {field} {key}: {n!r}")
    return out


def test_every_fund_field_and_cause_has_a_recorded_number():
    assert problems(load(PROJECT)["vars"]["cmp_name_max"], closed_list(load(MODEL_YML))) == []


def test_the_check_finds_a_missing_cause_and_a_bad_number():
    # false-positive guard: a planted var with a cause missing and a negative number is reported; a complete one is not
    causes = {"convention", "not_yet_explained"}
    full = {"1": {f: {"convention": 1, "not_yet_explained": 0} for f in FIELDS}}
    assert problems(full, causes) == []
    bad = {"1": {"issuer": {"convention": -1}, "instrument_text": {"convention": 1, "not_yet_explained": 0}}}
    found = problems(bad, causes)
    assert any("missing ['not_yet_explained']" in p for p in found) and any("-1" in p for p in found)


def test_the_unexplained_ceilings_are_the_measured_counts():
    # measured 2026-11-28 after the fix round: not_yet_explained 5 issuer rows and 3 instrument rows over the five funds, every one listed in
    # docs/l9_not_yet_explained.csv. The number rose from 3 + 3 because three causes were narrowed (no cause was widened to keep it small).
    # L11 part B (2026-11-29): 5 -> 6 issuer and 3 -> 5 instrument rows, three Apollo positions a correction made published whose printed row
    # is now read after corrections (they were warehouse_whole_label_no_page_row); listed in the same file.
    var = load(PROJECT)["vars"]["cmp_name_max"]
    assert sum(f["issuer"]["not_yet_explained"] for f in var.values()) == 6
    assert sum(f["instrument_text"]["not_yet_explained"] for f in var.values()) == 5


def test_the_floor_is_stated():
    assert load(PROJECT)["vars"]["cmp_name_min_chars"] == 4
