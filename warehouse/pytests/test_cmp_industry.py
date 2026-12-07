"""Text slice I task I7: cmp_industry compares this layer's industry and sectors with production's.

1. Nothing outside the comparison models reads cmp_industry: no model whose name does not start cmp_ has it among its ancestors (production's
   values feed nothing). The graph is the one test_text_models_no_production.py reads from the SQL files.
2. dbt_project.yml var cmp_industry_max records, for every fund, field and cause of the closed list (production_no_row included, zero
   included), the number of rows of cmp_industry. The two generic tests (baseline_cmp_industry_above, an error; baseline_cmp_industry_moved,
   a warning) read it; a fund or a cause missing from it would be counted nowhere, so it is read against the model's accepted values.
3. The not_yet_explained ceilings per fund and field equal the rows listed in docs/i7_not_yet_explained.csv, so every unexplained row is
   named.
"""
import csv
from pathlib import Path

import yaml

from test_text_models_no_production import _ancestors, _graph

WAREHOUSE = Path(__file__).resolve().parent.parent
PROJECT = WAREHOUSE / "dbt_project.yml"
MODEL_YML = WAREHOUSE / "models" / "intermediate" / "_cmp_industry.yml"
NYE_CSV = WAREHOUSE / "docs" / "i7_not_yet_explained.csv"
FIELDS = {"industry_text", "industry_filled", "sector", "industry_group", "sub_industry", "company_sector"}


def load(path):
    with open(path, encoding="utf-8") as fh:
        return yaml.safe_load(fh)


def readers_outside_cmp(graph, model="cmp_industry"):
    return sorted(name for name in graph if not name.startswith("cmp_") and model in _ancestors(graph, name))


def test_nothing_outside_the_comparison_reads_cmp_industry():
    graph = _graph()
    assert "cmp_industry" in graph
    assert "stg_holdings" in _ancestors(graph, "cmp_industry")
    assert readers_outside_cmp(graph) == []


def test_the_reader_check_bites():
    # false-positive guards: a mart that gained a path to cmp_industry (directly or through a model in between) is found; a cmp_ model
    # reading it and a model with no path are not
    toy = {"mart_x": {"y"}, "y": {"cmp_industry"}, "cmp_other": {"cmp_industry"}, "int_z": {"int_industry_corrected"}, "cmp_industry": set()}
    assert readers_outside_cmp(toy) == ["mart_x", "y"]


def closed_list(models_yml):
    for model in models_yml["models"]:
        if model["name"] != "cmp_industry":
            continue
        for column in model["columns"]:
            if column["name"] == "cause":
                return set(column["data_tests"][0]["accepted_values"]["arguments"]["values"])
    raise AssertionError("cmp_industry cause column not found")


def problems(var, causes):
    out = []
    if not var:
        return ["no funds in cmp_industry_max"]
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
    causes = closed_list(load(MODEL_YML))
    assert {"production_no_row", "not_yet_explained"} <= causes
    assert problems(load(PROJECT)["vars"]["cmp_industry_max"], causes) == []


def test_the_ceiling_check_finds_a_missing_cause_and_a_bad_number():
    causes = {"correction", "not_yet_explained"}
    full = {"1": {f: {"correction": 0, "not_yet_explained": 1} for f in FIELDS}}
    assert problems(full, causes) == []
    bad = {"1": dict(full["1"], sector={"correction": -1})}
    found = problems(bad, causes)
    assert any("missing ['not_yet_explained']" in p for p in found) and any("-1" in p for p in found)


def nye_per_key(rows):
    per_key = {}
    for r in rows:
        per_key[(r["cik"], r["field"])] = per_key.get((r["cik"], r["field"]), 0) + 1
    return per_key


def listing_problems(var, rows):
    per_key = nye_per_key(rows)
    out = []
    for cik, fields in var.items():
        for field, keys in fields.items():
            if keys["not_yet_explained"] != per_key.get((cik, field), 0):
                out.append(f"{cik} {field}: ceiling {keys['not_yet_explained']} listed {per_key.get((cik, field), 0)}")
    for cik, field in per_key:
        if field not in var.get(cik, {}):
            out.append(f"{cik} {field}: listed, no ceiling")
    return out


def test_every_unexplained_row_is_listed():
    var = load(PROJECT)["vars"]["cmp_industry_max"]
    with open(NYE_CSV, encoding="utf-8", newline="") as fh:
        rows = list(csv.DictReader(fh))
    assert listing_problems(var, rows) == []


def test_the_listing_check_finds_a_missing_row():
    # false-positive guard: a ceiling of 1 with no listed row, and a listed row with no ceiling, are both reported
    var = {"1": {"sector": {"not_yet_explained": 1}}}
    assert listing_problems(var, [{"cik": "1", "field": "sector"}]) == []
    assert listing_problems(var, []) == ["1 sector: ceiling 1 listed 0"]
    assert listing_problems({"1": {"sector": {"not_yet_explained": 0}}}, [{"cik": "2", "field": "sector"}]) == ["2 sector: listed, no ceiling"]
