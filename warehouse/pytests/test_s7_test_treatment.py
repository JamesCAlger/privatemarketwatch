"""Slice 6 S7 (2026-12-15; plan S7, spec 2.5, owner ruling "a count must be taken at the final value").

Every data test that warned on 2026-12-15 has one treatment in docs/s7_test_treatment.csv: pin, covered, finding, or
undecided_stopped. This file holds the treatment table, the tests and dbt_project.yml together:

- No data test keeps a ceiling above zero (error_if '>' a number above 0) unless it is listed undecided in the table.
- A pinned test uses macro pin_config (it fails on a change in either direction) and has a dated reason in var pin_reason; every
  test the table pins is pinned and has a reason, and every reason names a pinned test.
- A warn-only test (severity warn) is listed undecided in the table or is one of the known rise guards below, each with why.
- A test the table marks covered or finding is gone (no file, no yml entry), has no ceiling left in baseline_max, and is in var
  s7_removed_tests.
- Every test with a ceiling or a pin that reads an intermediate reader model (READERS) names the model that supersedes it in the
  table; the list is printed (run pytest with -s to see it). A test on such a reader with no entry, or an entry that does not name
  the superseding model, fails.

The files are read as text; nothing runs dbt.
"""
import csv
import re
from pathlib import Path

import yaml

WAREHOUSE = Path(__file__).resolve().parent.parent
PROJECT = WAREHOUSE / "dbt_project.yml"
TABLE = WAREHOUSE / "docs" / "s7_test_treatment.csv"
TREATMENTS = {"pin", "covered", "finding", "undecided_stopped"}

# Intermediate reader models that a later reader replaced, and the model that supersedes each (owner ruling after S0).
READERS = {
    "int_field_read": "int_field_normalised",
    "int_field_normalised": "int_observation_field",
    "int_source_row": "int_row_corrected",
    "int_text_reference_rate_read": "int_text_rate_read",
    "int_text_rate_read_cell": "int_unresolved_reason",
    "int_text_check_leg_arithmetic": "int_rate_legs_detail",
    "int_text_check_legend_code": "int_text_rate_read",
}

# Warn-only tests (severity warn) that did not warn on 2026-12-15 and are not S7 treatments: each returns a row only when a count
# moves from its recorded number (the moved tests of the three name, class and industry comparisons) or rises above a per-fund
# ceiling written inside its SQL (the rise guards). They were left as they are (scope reset: no new check, no change of severity).
WARN_ONLY_KNOWN = {
    "baseline_cmp_block_production_only_miss", "baseline_fact_fund_period_blocks_outside",
    "baseline_fact_fund_period_industry_shares_outside", "baseline_int_aggregate_twins_by_fund",
    "baseline_int_block_check_fund_agreement", "baseline_int_block_not_tied", "baseline_int_correction_class_outcomes",
    "baseline_int_correction_industry_outcomes", "baseline_int_row_coverage_finding", "baseline_int_source_row_rule_10_by_fund",
    "class_text_conditional_unfired", "cmp_class_prod_value_drift", "industry_freshness_moved_fund_ceiling",
    "int_class_corrected_page_heading_rules", "int_class_read_basis_not_a_correction_target", "int_class_value_candidate_fund_ceiling",
    "int_text_class_constraint_fund_ceiling", "int_text_class_freshness_fund_ceiling", "int_text_class_held_fund_ceiling",
    "int_text_class_no_value_fund_ceiling", "int_text_class_rollup_incomplete_fund_ceiling",
}
# the three moved tests are generic instances (direction moved); their macros are warn-only for that direction
WARN_ONLY_GENERIC_MOVED = {"baseline_cmp_name_cause", "baseline_cmp_class_cause", "baseline_cmp_industry_cause"}

REF = re.compile(r"ref\(\s*['\"]([A-Za-z0-9_]+)['\"]\s*\)")
MACRO_DEF = re.compile(r"\{%-?\s*macro\s+([A-Za-z0-9_]+)\s*\(")
JINJA = re.compile(r"\{\{.*?\}\}|\{%.*?%\}", re.S)
CALL = re.compile(r"([A-Za-z_][A-Za-z0-9_]*)\s*\(")
CONFIG = re.compile(r"\{\{\s*config\((.*?)\)\s*\}\}", re.S)
CEILING_VAR = re.compile(r"error_if\s*=\s*'>'\s*~\s*var\('([a-z0-9_]+)'\)(?:\['([A-Za-z0-9_]+)'\])?")
CEILING_LIT = re.compile(r"error_if\s*=\s*'>\s*(\d+)'")
PIN_VAR = re.compile(r"pin_config\(var\('([a-z0-9_]+)'\)(?:\['([A-Za-z0-9_]+)'\])?")


def load_project():
    with open(PROJECT, encoding="utf-8") as fh:
        return yaml.safe_load(fh)


def load_table():
    with open(TABLE, encoding="utf-8", newline="") as fh:
        return {row["test"]: row for row in csv.DictReader(fh)}


def macro_bodies():
    """macro name -> body text, for every macro under macros/ (the refs a macro makes count for the test that calls it)."""
    bodies = {}
    for path in (WAREHOUSE / "macros").glob("*.sql"):
        text = path.read_text(encoding="utf-8")
        starts = [(m.group(1), m.start()) for m in MACRO_DEF.finditer(text)]
        for i, (name, start) in enumerate(starts):
            bodies[name] = text[start:starts[i + 1][1] if i + 1 < len(starts) else len(text)]
    return bodies


def refs_of(text, macros, seen=None):
    seen = set() if seen is None else seen
    refs = set(REF.findall(text))
    for block in JINJA.findall(text):
        for name in CALL.findall(block):
            if name in macros and name not in seen:
                seen.add(name)
                refs |= refs_of(macros[name], macros, seen)
    return refs


def singular_tests():
    """name -> {refs, pinned, ceiling (int or None), warn_only} for every tests/*.sql (not the generic macros)."""
    out, macros = {}, macro_bodies()
    for path in sorted((WAREHOUSE / "tests").glob("*.sql")):
        text = path.read_text(encoding="utf-8")
        configs = " ".join(CONFIG.findall(text))
        out[path.stem] = {"refs": refs_of(text, macros), "pinned": "pin_config(" in configs,
                          "ceiling_expr": CEILING_VAR.search(configs), "ceiling_lit": CEILING_LIT.search(configs),
                          "warn_only": "severity='warn'" in configs.replace('"', "'"), "_text": text}
    return out


def generic_macros():
    """macro name -> {pinned, ceiling, warn_only} for every tests/generic/*.sql."""
    out = {}
    for path in sorted((WAREHOUSE / "tests" / "generic").glob("*.sql")):
        text = path.read_text(encoding="utf-8")
        name = re.search(r"\{%\s*test\s+(\w+)\(", text).group(1)
        out[name] = {"pinned": "pin_config(" in text, "ceiling": bool(re.search(r"error_if\s*=\s*'>'\s*~", text)),
                     "warn_only": "severity='warn'" in text}
    return out


def generic_instances():
    """test name -> (macro, model) for every generic test entry with a name in the models' yml."""
    out = {}
    for path in sorted((WAREHOUSE / "models").rglob("*.yml")):
        doc = yaml.safe_load(path.read_text(encoding="utf-8")) or {}
        for model in doc.get("models") or []:
            for entry in model.get("data_tests") or []:
                if isinstance(entry, dict):
                    for macro, spec in entry.items():
                        if isinstance(spec, dict) and spec.get("name"):
                            out[spec["name"]] = (macro, model["name"], spec.get("arguments") or {})
    return out


def resolve(project, match):
    var, key = match.group(1), match.group(2)
    value = project["vars"].get(var)
    if key is not None:
        value = (value or {}).get(key)
    return value if isinstance(value, (int, float)) or value is None else "unresolved:%s" % match.group(0)


def problems(project, table, singular, macros, instances):
    out = []
    for name, row in table.items():
        if row["treatment"] not in TREATMENTS:
            out.append("%s: treatment %r is not one of %s" % (name, row["treatment"], sorted(TREATMENTS)))
    pin_reason = project["vars"].get("pin_reason") or {}
    removed = project["vars"].get("s7_removed_tests") or {}
    baseline_max = project["vars"].get("baseline_max") or {}
    undecided = {n for n, r in table.items() if r["treatment"] == "undecided_stopped"}

    pinned = {n for n, t in singular.items() if t["pinned"]}
    pinned |= {n for n, (macro, _, _) in instances.items() if macros.get(macro, {}).get("pinned")}
    # ceilings above zero
    for name, t in singular.items():
        value = None
        if t["ceiling_expr"]:
            value = resolve(project, t["ceiling_expr"])
            if value is None:
                out.append("%s: its ceiling var %s does not resolve" % (name, t["ceiling_expr"].group(0)))
                continue
        elif t["ceiling_lit"]:
            value = int(t["ceiling_lit"].group(1))
        if value and int(value) > 0 and name not in undecided:
            out.append("%s: a ceiling above zero (%s) that is neither pinned nor listed undecided" % (name, value))
    for macro, m in macros.items():
        if m["ceiling"] and not m["pinned"]:
            out.append("generic %s: a ceiling macro that is not pinned" % macro)
    # warn-only tests
    for name, t in singular.items():
        if t["warn_only"] and name not in undecided and name not in WARN_ONLY_KNOWN:
            out.append("%s: warn-only, neither listed undecided nor a known rise guard" % name)
    for macro, m in macros.items():
        if m["warn_only"] and macro not in WARN_ONLY_GENERIC_MOVED:
            out.append("generic %s: warn-only and not a known moved test" % macro)
    # pins and reasons
    for name, row in table.items():
        if row["treatment"] == "pin":
            if name not in pinned:
                out.append("%s: the table pins it, but it is not pinned (macro pin_config)" % name)
            if not str(pin_reason.get(name, "")).startswith("20"):
                out.append("%s: pinned without a dated reason in var pin_reason" % name)
            if re.search(r"owner_review|not_yet_explained|_nye_", name) and "OPEN" not in str(pin_reason.get(name, "")):
                out.append("%s: an open cause whose pin reason does not say it is open" % name)
    for name in pin_reason:
        if name not in pinned:
            out.append("%s: var pin_reason names a test that is not pinned" % name)
        if table.get(name, {}).get("treatment") != "pin":
            out.append("%s: var pin_reason names a test the table does not pin" % name)
    # removed tests
    for name, row in table.items():
        if row["treatment"] in ("covered", "finding"):
            if name in singular or name in instances:
                out.append("%s: marked %s but the test still exists" % (name, row["treatment"]))
            if name not in removed:
                out.append("%s: marked %s but not in var s7_removed_tests" % (name, row["treatment"]))
            if not row["covered_by_or_finding_source"]:
                out.append("%s: marked %s with no finding source" % (name, row["treatment"]))
            key = name[len("baseline_"):] if name.startswith("baseline_") else name
            if key in baseline_max:
                out.append("%s: its ceiling %s is still in baseline_max" % (name, key))
    for name in removed:
        if table.get(name, {}).get("treatment") not in ("covered", "finding"):
            out.append("%s: in var s7_removed_tests but the table does not mark it covered or finding" % name)
    # intermediate readers
    for name, refs, nonzero in reader_tests(project, singular, macros, instances):
        for reader in sorted(refs & set(READERS)):
            if not nonzero:
                continue
            row = table.get(name)
            if row is None or READERS[reader] not in row["covered_by_or_finding_source"]:
                out.append("%s: reads the intermediate reader %s and does not name %s, which supersedes it"
                           % (name, reader, READERS[reader]))
    return out


def reader_tests(project, singular, macros, instances):
    """(test, models it reads, whether it has a ceiling or pin above zero) for every test with a ceiling or a pin."""
    out = []
    for name, t in singular.items():
        if t["pinned"] or t["ceiling_expr"] or t["ceiling_lit"]:
            expr = t["ceiling_expr"] or PIN_VAR.search(t.get("_text", ""))
            value = resolve(project, expr) if expr else None
            if value is None and t["ceiling_lit"]:
                value = int(t["ceiling_lit"].group(1))
            out.append((name, t["refs"], value is None or isinstance(value, str) or int(value) > 0))
    for name, (macro, model, args) in instances.items():
        m = macros.get(macro, {})
        if m.get("pinned") or m.get("ceiling"):
            value = None
            if macro == "baseline_normalised_unresolved":
                value = (project["vars"].get("baseline_max") or {}).get(
                    "int_field_normalised_unresolved_%s_%s" % (args.get("field"), args.get("reason")))
            out.append((name, {model}, value is None or int(value) > 0))
    return out



def test_treatments_hold_together():
    project, table = load_project(), load_table()
    assert len(table) >= 150
    found = problems(project, table, singular_tests(), generic_macros(), generic_instances())
    for line in found:
        print(line)
    assert found == []


def test_tests_on_intermediate_readers_are_listed():
    project, table = load_project(), load_table()
    listed = []
    for name, refs, nonzero in reader_tests(project, singular_tests(), generic_macros(), generic_instances()):
        for reader in sorted(refs & set(READERS)):
            listed.append((name, reader, READERS[reader], nonzero))
    for name, reader, superseding, nonzero in sorted(listed):
        print("%s reads %s, superseded by %s%s" % (name, reader, superseding, "" if nonzero else " (ceiling or pin at 0: a guard that the count stays 0)"))
    # the readers named in the owner ruling are seen: the normalised unresolved pins and the reference-rate column test
    assert any(n.startswith("baseline_int_field_normalised_unresolved_") for n, _, _, _ in listed)
    assert ("baseline_int_text_reference_rate_column_not_found", "int_text_reference_rate_read", "int_text_rate_read", True) in listed


def test_no_warning_test_left_unpinned_in_the_table():
    table = load_table()
    counts = {}
    for row in table.values():
        counts[row["treatment"]] = counts.get(row["treatment"], 0) + 1
    assert counts.get("pin", 0) > 0 and counts.get("covered", 0) > 0 and counts.get("finding", 0) > 0
    for row in table.values():
        if row["treatment"] == "pin":
            assert row["pinned_count"] == row["count_at_start"], row["test"]


def test_the_check_bites():
    # caught: a ceiling above zero that is not pinned; a pin with no reason; a covered test still present; a test on a reader with no
    # superseding model named; an open cause whose reason hides it. FALSE POSITIVE: a ceiling of zero passes.
    project = {"vars": {"baseline_max": {"a": 5, "z": 0, "gone": 3}, "pin_reason": {"p_owner_review": "2026-12-15 x"},
                        "s7_removed_tests": {}}}
    table = {
        "p_owner_review": {"test": "p_owner_review", "treatment": "pin", "covered_by_or_finding_source": ""},
        "q": {"test": "q", "treatment": "pin", "covered_by_or_finding_source": ""},
        "baseline_gone": {"test": "baseline_gone", "treatment": "covered", "covered_by_or_finding_source": "int_x_finding"},
    }
    singular = {
        "a": {"refs": set(), "pinned": False, "ceiling_expr": re.search(CEILING_VAR, "error_if='>' ~ var('baseline_max')['a']"),
              "ceiling_lit": None, "warn_only": False, "_text": ""},
        "z": {"refs": set(), "pinned": False, "ceiling_expr": re.search(CEILING_VAR, "error_if='>' ~ var('baseline_max')['z']"),
              "ceiling_lit": None, "warn_only": False, "_text": ""},
        "p_owner_review": {"refs": {"int_field_normalised"}, "pinned": True, "ceiling_expr": None, "ceiling_lit": None,
                           "warn_only": False, "_text": "pin_config(var('baseline_max')['a'])"},
        "baseline_gone": {"refs": set(), "pinned": False, "ceiling_expr": None, "ceiling_lit": None, "warn_only": False, "_text": ""},
    }
    found = problems(project, table, singular, {}, {})
    text = "\n".join(found)
    assert "a: a ceiling above zero" in text
    assert "z: a ceiling above zero" not in text
    assert "q: the table pins it, but it is not pinned" in text and "q: pinned without a dated reason" in text
    assert "p_owner_review: an open cause whose pin reason does not say it is open" in text
    assert "baseline_gone: marked covered but the test still exists" in text
    assert "baseline_gone: its ceiling gone is still in baseline_max" in text
    assert "p_owner_review: reads the intermediate reader int_field_normalised" in text
