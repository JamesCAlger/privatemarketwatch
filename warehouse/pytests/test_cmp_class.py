"""Text slice C task C11: cmp_class compares this layer's class with production's.

1. Nothing outside the comparison models reads cmp_class: no model whose name does not start cmp_ has it among its ancestors (production's
   values feed nothing). The graph is the one test_text_models_no_production.py reads from the SQL files.
2. dbt_project.yml var cmp_class_max records, for every fund, field and cause of the closed list plus not_in_production (zero included), the
   number of rows of cmp_class. The two generic tests (baseline_cmp_class_above, baseline_cmp_class_moved, both warnings) read it; a fund or a
   cause missing from it would be counted nowhere, so it is read against the model's accepted values.
3. The not_yet_explained ceilings sum to the rows listed in docs/c11_not_yet_explained.csv, so every unexplained row is named.
"""
import csv
from pathlib import Path

import yaml

from test_text_models_no_production import _ancestors, _graph

WAREHOUSE = Path(__file__).resolve().parent.parent
PROJECT = WAREHOUSE / "dbt_project.yml"
MODEL_YML = WAREHOUSE / "models" / "intermediate" / "compare" / "_cmp_class.yml"
NYE_CSV = WAREHOUSE / "docs" / "c11_not_yet_explained.csv"
FIELDS = {"asset_category", "lien_position", "instrument_type", "asset_class", "exposure_type", "index_classification"}


def load(path):
    with open(path, encoding="utf-8") as fh:
        return yaml.safe_load(fh)


def readers_outside_cmp(graph, model="cmp_class"):
    return sorted(name for name in graph if not name.startswith("cmp_") and model in _ancestors(graph, name))


def test_nothing_outside_the_comparison_reads_cmp_class():
    graph = _graph()
    assert "cmp_class" in graph
    assert "fact_observation" in _ancestors(graph, "cmp_class")
    assert readers_outside_cmp(graph) == []


def test_the_reader_check_bites():
    # false-positive guards: a mart that gained a path to cmp_class (directly or through a model in between) is found; a cmp_ model reading it
    # and a model with no path are not
    toy = {"mart_x": {"y"}, "y": {"cmp_class"}, "cmp_other": {"cmp_class"}, "int_z": {"int_class_corrected"}, "cmp_class": set()}
    assert readers_outside_cmp(toy) == ["mart_x", "y"]


def closed_list(models_yml):
    for model in models_yml["models"]:
        if model["name"] != "cmp_class":
            continue
        for column in model["columns"]:
            if column["name"] == "cause":
                values = column["data_tests"][0]["accepted_values"]["arguments"]["values"]
                return set(values) | {"not_in_production"}
    raise AssertionError("cmp_class cause column not found")


def problems(var, causes):
    out = []
    if not var:
        return ["no funds in cmp_class_max"]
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
    assert problems(load(PROJECT)["vars"]["cmp_class_max"], closed_list(load(MODEL_YML))) == []


def test_the_ceiling_check_finds_a_missing_cause_and_a_bad_number():
    causes = {"old_wrong", "not_yet_explained"}
    full = {"1": {f: {"old_wrong": 0, "not_yet_explained": 1} for f in FIELDS}}
    assert problems(full, causes) == []
    bad = {"1": dict(full["1"], asset_category={"old_wrong": -1})}
    found = problems(bad, causes)
    assert any("missing ['not_yet_explained']" in p for p in found) and any("-1" in p for p in found)


def test_every_unexplained_row_is_listed():
    # measured 2026-11-30: the not_yet_explained ceilings per fund and field, summed, equal the rows of docs/c11_not_yet_explained.csv
    var = load(PROJECT)["vars"]["cmp_class_max"]
    total = sum(keys["not_yet_explained"] for fields in var.values() for keys in fields.values())
    with open(NYE_CSV, encoding="utf-8", newline="") as fh:
        rows = list(csv.DictReader(fh))
    assert total == len(rows)
    per_key = {}
    for r in rows:
        per_key[(r["cik"], r["field"])] = per_key.get((r["cik"], r["field"]), 0) + 1
    for cik, fields in var.items():
        for field, keys in fields.items():
            assert keys["not_yet_explained"] == per_key.get((cik, field), 0), (cik, field)
