import ast
import copy
import json
import os
import re
import shutil
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from clearing import package  # noqa: E402
from readings_loader import LoadError, corrections_store  # noqa: E402

WAREHOUSE = Path(__file__).resolve().parents[1]
FINDING = {"finding_id": "c:x", "cik": "0000000001", "kind": "disposable_citation"}
LINE = {"accession": "A", "context_id": "c-1", "field": "basis_spread", "old": "0.5", "new": "4.5",
        "quote": {"accession": "A", "where": "row", "index": "40", "text": "S+450"}, "via": None}


def _fix(**over):
    pkg = package.template("c:x")
    pkg.update(outcome="fix", fix={"lines": [copy.deepcopy(LINE)], "rule_entries": [], "code_change": None}, notes="n")
    pkg.update(over)
    return pkg


def test_a_valid_fix_passes():
    assert package.validate(_fix(), FINDING) == []


@pytest.mark.parametrize("mutate, message", [
    (lambda p: p.update(outcome="maybe"), "outcome"),
    (lambda p: p["fix"]["lines"][0].update(field="coupon_type"), "field"),
    (lambda p: p["fix"]["lines"][0].update(old=""), "old"),
    (lambda p: p["fix"]["lines"][0]["quote"].update(where="page 7"), "where"),
    (lambda p: p["fix"]["lines"].append(dict(LINE)), "twice"),
    (lambda p: p.update(extra=1), "unknown key"),
    (lambda p: p.update(finding_id="c:y"), "finding_id"),
    (lambda p: p["fix"]["rule_entries"].append({"action": "class_text", "target": "class_text", "evidence": "e",
                                                 "valid_from": "2025-01-01"}), "generator"),
    (lambda p: p.update(close={"class": "as_filed"}), "close"),
])
def test_invalid_forms_are_refused(mutate, message):
    pkg = _fix()
    mutate(pkg)
    assert any(message in e for e in package.validate(pkg, FINDING))


def test_every_warehouse_field_maps_to_an_observation_field():
    text = (WAREHOUSE / "macros" / "observation.sql").read_text(encoding="utf-8")
    for field in package.WAREHOUSE_FIELDS.values():
        assert re.search(r"\b%s\b" % field, text), field


def test_generator_actions_cover_every_generator():
    found = set()
    for script in list((WAREHOUSE / "scripts" / "text").glob("*_to_wrappers.py")) + \
            list((WAREHOUSE / "scripts" / "totals").glob("*_to_wrappers.py")):
        found |= set(re.findall(r"\"action\":\s*\"([a-z_]+)\"", script.read_text(encoding="utf-8")))
    assert found and found <= package.GENERATOR_ACTIONS


def test_lines_become_warehouse_corrections_the_loader_accepts(tmp_path):
    inputs = tmp_path / "inputs"
    shutil.copytree(WAREHOUSE / "ci" / "fixture" / "corrections", inputs / "corrections")
    shutil.copytree(WAREHOUSE / "ci" / "fixture" / "wrappers", inputs / "wrappers")
    changes = package.to_changes(_fix(), cik="0000000001", report_dates={"A": "2026-03-31"}, batch_id="b1",
                                 finding_id="c:x", today="2026-12-18")
    (row,) = changes["corrections"]
    assert (row["store"], row["expected_value"], row["value"], row["kind"]) == ("warehouse", "0.5", "4.5", "value")
    assert package.apply(changes, inputs, "0000000001") == ["corrections/0000000001.csv"]
    loaded, _, _ = corrections_store.read_store(inputs / "corrections", ["0000000001"])
    assert any(r["store"] == "warehouse" and r["expected_value"] == "0.5" for r in loaded)


def test_apply_refuses_the_repositorys_own_folders():
    with pytest.raises(ValueError, match="repository"):
        package.apply({"corrections": [], "rule_entries": []}, WAREHOUSE, "0000000001")


# --- added beyond the brief's listed tests ------------------------------------------------------------------------------------

def _inputs(tmp_path):
    inputs = tmp_path / "inputs"
    shutil.copytree(WAREHOUSE / "ci" / "fixture" / "corrections", inputs / "corrections")
    shutil.copytree(WAREHOUSE / "ci" / "fixture" / "wrappers", inputs / "wrappers")
    return inputs


RULE = {"target": "role", "action": "position_without_term_fact", "evidence": "Row 40 of A prints a position with no term.",
        "valid_from": "2026-01-01", "label": "Acme Corp | First lien"}


def _close(**over):
    pkg = package.template("c:x")
    pkg.update(outcome="close", notes="n", close={
        "class": "as_filed", "quote": {"accession": "A", "where": "row", "index": "40", "text": "S+450"},
        "rows_read": [{"accession": "A", "context_id": "c-1", "fits": True, "note": "prints S+450"}]})
    pkg.update(over)
    return pkg


def _errors(pkg):
    return package.validate(pkg, FINDING)


def _refused(pkg, message):
    errors = _errors(pkg)
    assert errors and any(message in e for e in errors), errors


# the template and the case folder's form

def test_the_template_is_the_empty_version_1_form():
    assert package.template("c:x") == {"form_version": 1, "finding_id": "c:x", "outcome": None, "fix": None, "close": None,
                                       "notes": ""}


def test_the_empty_template_is_not_a_valid_answer():
    _refused(package.template("c:x"), "outcome")


# the four outcomes

@pytest.mark.parametrize("bad", [[], {}])
def test_container_values_return_field_errors_instead_of_raising(bad):
    pkg = _close()
    pkg["close"]["class"] = bad
    _refused(pkg, "close.class")
    pkg = _fix()
    pkg["fix"]["lines"][0]["field"] = bad
    pkg["fix"]["rule_entries"] = [dict(RULE, action=bad, target=bad)]
    errors = _errors(pkg)
    for key in ("lines[0].field", "rule_entries[0].action", "rule_entries[0].target"):
        assert any(f"fix.{key}:" in error for error in errors)


def test_a_valid_close_passes():
    assert _errors(_close()) == []


@pytest.mark.parametrize("cls", ["as_filed", "not_applicable", "informational"])
def test_every_seed_disposition_class_passes(cls):
    pkg = _close()
    pkg["close"]["class"] = cls
    assert _errors(pkg) == []


@pytest.mark.parametrize("mutate, message", [
    (lambda p: p["close"].update({"class": "rule_problem"}), "class"),
    (lambda p: p["close"].update({"class": "false_alarm"}), "class"),
    (lambda p: p["close"].update(rows_read=[]), "rows_read"),
    (lambda p: p["close"]["rows_read"][0].update(fits="yes"), "fits"),
    (lambda p: p["close"]["rows_read"][0].update(extra=1), "unknown key"),
    (lambda p: p["close"]["rows_read"][0].pop("note"), "missing key"),
    (lambda p: p["close"].update(quote=None), "quote"),
    (lambda p: p["close"]["quote"].update(where="page 7"), "where"),
    (lambda p: p["close"].update(extra=1), "unknown key"),
    (lambda p: p.update(fix={"lines": [dict(LINE)], "rule_entries": [], "code_change": None}), "fix"),
    (lambda p: p.update(close=None), "close"),
])
def test_invalid_closes_are_refused(mutate, message):
    pkg = _close()
    mutate(pkg)
    _refused(pkg, message)


@pytest.mark.parametrize("outcome", ["check_misfires", "cannot_tell"])
def test_check_misfires_and_cannot_tell_hold_neither_fix_nor_close(outcome):
    pkg = package.template("c:x")
    pkg.update(outcome=outcome, notes="the check reads the wrong column")
    assert _errors(pkg) == []
    with_fix = copy.deepcopy(pkg)
    with_fix["fix"] = {"lines": [dict(LINE)], "rule_entries": [], "code_change": None}
    _refused(with_fix, "fix")
    with_close = copy.deepcopy(_close())
    with_close["outcome"] = outcome
    _refused(with_close, "close")


def test_a_fix_needs_at_least_one_line():
    pkg = _fix()
    pkg["fix"]["lines"] = []
    _refused(pkg, "lines")


def test_a_fix_with_no_fix_object_is_refused():
    _refused(_fix(fix=None), "fix")


# top-level form

@pytest.mark.parametrize("mutate, message", [
    (lambda p: p.update(form_version=2), "form_version"),
    (lambda p: p.pop("notes"), "missing key"),
    (lambda p: p.update(notes=None), "notes"),
    (lambda p: p["fix"].update(extra=1), "unknown key"),
    (lambda p: p["fix"]["lines"][0].update(extra=1), "unknown key"),
    (lambda p: p["fix"]["lines"][0]["quote"].update(extra=1), "unknown key"),
    (lambda p: p["fix"]["lines"][0].pop("via"), "missing key"),
])
def test_form_shape_refusals(mutate, message):
    pkg = _fix()
    mutate(pkg)
    _refused(pkg, message)


def test_a_form_that_is_not_an_object_is_refused():
    _refused([], "object")


# lines: field, old, new, quote, via

@pytest.mark.parametrize("field", sorted(package.WAREHOUSE_FIELDS))
def test_every_warehouse_field_is_accepted_on_a_line(field):
    pkg = _fix()
    pkg["fix"]["lines"][0]["field"] = field
    assert _errors(pkg) == []


@pytest.mark.parametrize("field", ["coupon_type", "principal_fx_status", "fair_value_currency", "maturity_precision",
                                   "spread", "shares", "issuer_category", ""])
def test_fields_that_are_not_warehouse_correction_fields_are_refused(field):
    pkg = _fix()
    pkg["fix"]["lines"][0]["field"] = field
    _refused(pkg, "field")


@pytest.mark.parametrize("old", ["", "   ", None, 0.5])
def test_old_must_be_the_text_value_before_shows(old):
    pkg = _fix()
    pkg["fix"]["lines"][0]["old"] = old
    _refused(pkg, "old")


def test_old_empty_marker_is_accepted():
    pkg = _fix()
    pkg["fix"]["lines"][0]["old"] = "(empty)"
    assert _errors(pkg) == []


def test_empty_new_withdraws_and_is_accepted():
    pkg = _fix()
    pkg["fix"]["lines"][0]["new"] = ""
    assert _errors(pkg) == []


def test_new_must_be_text():
    pkg = _fix()
    pkg["fix"]["lines"][0]["new"] = 4.5
    _refused(pkg, "new")


@pytest.mark.parametrize("where", ["row", "footnote", "text_block"])
def test_every_quote_place_is_accepted(where):
    pkg = _fix()
    pkg["fix"]["lines"][0]["quote"]["where"] = where
    assert _errors(pkg) == []


@pytest.mark.parametrize("length, ok", [(1, True), (2000, True), (0, False), (2001, False)])
def test_quote_text_is_1_to_2000_characters(length, ok):
    pkg = _fix()
    pkg["fix"]["lines"][0]["quote"]["text"] = "x" * length
    if ok:
        assert _errors(pkg) == []
    else:
        _refused(pkg, "text")


@pytest.mark.parametrize("key", ["accession", "context_id"])
def test_a_line_needs_its_row(key):
    pkg = _fix()
    pkg["fix"]["lines"][0][key] = ""
    _refused(pkg, key)


def test_two_fields_of_one_row_are_not_twice():
    pkg = _fix()
    pkg["fix"]["lines"].append(dict(LINE, field="interest_rate"))
    pkg["fix"]["lines"].append(dict(LINE, context_id="c-2"))
    assert _errors(pkg) == []


def test_via_names_a_rule_entry():
    pkg = _fix()
    pkg["fix"]["rule_entries"] = [dict(RULE)]
    pkg["fix"]["lines"][0]["via"] = 0
    assert _errors(pkg) == []


@pytest.mark.parametrize("via", [1, -1, "0", True, 0.0])
def test_via_outside_the_rule_entries_is_refused(via):
    pkg = _fix()
    pkg["fix"]["rule_entries"] = [dict(RULE)]
    pkg["fix"]["lines"][0]["via"] = via
    _refused(pkg, "via")


# rule entries

def test_a_rule_entry_with_every_allowed_key_passes():
    pkg = _fix()
    pkg["fix"]["rule_entries"] = [dict(RULE, valid_to="2026-12-31", accession="0000000001-26-000011",
                                       label_pattern="acme corp", concept_namespace="http://fixturefund.example.com/*",
                                       concept_local="InvestmentOwned", feature="f", parameter={"a": "b"})]
    assert _errors(pkg) == []


@pytest.mark.parametrize("mutate, message", [
    (lambda r: r.update(action="industry_gics"), "generator"),
    (lambda r: r.update(target="footnote_status"), "generator"),
    (lambda r: r.update(axis="x"), "unknown key"),
    (lambda r: r.update(label_examples_match=["x"]), "unknown key"),
    (lambda r: r.pop("valid_from"), "valid_from"),
    (lambda r: r.update(valid_from="2026-1-1"), "valid_from"),
    (lambda r: r.update(valid_to="2025-12-31"), "valid_to"),
    (lambda r: r.pop("evidence"), "evidence"),
    (lambda r: r.update(action=""), "action"),
    (lambda r: r.update(parameter=3), "parameter"),
])
def test_invalid_rule_entries_are_refused(mutate, message):
    pkg = _fix()
    rule = dict(RULE)
    mutate(rule)
    pkg["fix"]["rule_entries"] = [rule]
    _refused(pkg, message)


@pytest.mark.parametrize("action", sorted(package.GENERATOR_ACTIONS))
def test_every_generator_action_is_refused(action):
    pkg = _fix()
    pkg["fix"]["rule_entries"] = [dict(RULE, action=action)]
    _refused(pkg, "generator")


# code_change

def test_a_code_change_is_a_valid_form():
    pkg = _fix()
    pkg["fix"]["code_change"] = "The class generator should read column 3."
    assert _errors(pkg) == []


@pytest.mark.parametrize("value", ["", 3])
def test_a_code_change_is_null_or_text(value):
    pkg = _fix()
    pkg["fix"]["code_change"] = value
    _refused(pkg, "code_change")


def test_apply_refuses_a_code_change(tmp_path):
    inputs = _inputs(tmp_path)
    pkg = _fix()
    pkg["fix"]["code_change"] = "Change the generator."
    changes = package.to_changes(pkg, cik="0000000001", report_dates={"A": "2026-03-31"}, batch_id="b1",
                                 finding_id="c:x", today="2026-12-18")
    assert changes["code_change"] == "Change the generator."
    before = (inputs / "corrections" / "0000000001.csv").read_bytes()
    with pytest.raises(ValueError, match="code_change"):
        package.apply(changes, inputs, "0000000001")
    assert (inputs / "corrections" / "0000000001.csv").read_bytes() == before


# load

def test_load_reads_a_utf8_form_and_keeps_printed_text(tmp_path):
    pkg = _fix()
    pkg["fix"]["lines"][0]["quote"]["text"] = "Soci\u00e9t\u00e9 G\u00e9n\u00e9rale \u2013 S+450"
    path = tmp_path / "package.json"
    path.write_text(json.dumps(pkg, ensure_ascii=False), encoding="utf-8")
    assert package.load(path) == pkg


def test_load_accepts_escaped_non_ascii(tmp_path):
    pkg = _fix()
    pkg["fix"]["lines"][0]["new"] = "\u00e9"
    path = tmp_path / "package.json"
    path.write_text(json.dumps(pkg), encoding="ascii")
    assert package.load(path)["fix"]["lines"][0]["new"] == "\u00e9"


def test_load_keeps_line_breaks_in_notes(tmp_path):
    pkg = _fix(notes="one\ntwo\tthree")
    path = tmp_path / "package.json"
    path.write_text(json.dumps(pkg), encoding="utf-8")
    assert package.load(path)["notes"] == "one\ntwo\tthree"


@pytest.mark.parametrize("bad", ["\u0000", "\u001b", "\u007f", "\u0085", "\u009f", "a\nb"])
def test_load_refuses_control_characters(tmp_path, bad):
    pkg = _fix()
    pkg["fix"]["lines"][0]["new"] = bad
    path = tmp_path / "package.json"
    path.write_text(json.dumps(pkg), encoding="utf-8")   # escaped as \uXXXX: legal JSON, still refused
    with pytest.raises(ValueError, match="control character"):
        package.load(path)


def test_load_refuses_a_control_character_in_a_key(tmp_path):
    path = tmp_path / "package.json"
    path.write_text('{"a\\u0001": 1}', encoding="utf-8")
    with pytest.raises(ValueError, match="control character"):
        package.load(path)


@pytest.mark.parametrize("raw", [b"\xff\xfe{}", b'{"a": 1, "a": 2}', b"[1]", b"{\"a\": NaN}", b"not json"])
def test_load_refuses_what_is_not_a_utf8_json_object(tmp_path, raw):
    path = tmp_path / "package.json"
    path.write_bytes(raw)
    with pytest.raises(ValueError):
        package.load(path)


# WAREHOUSE_FIELDS and GENERATOR_ACTIONS

def _observation_fields():
    text = (WAREHOUSE / "macros" / "observation.sql").read_text(encoding="utf-8")
    return set(re.findall(r"\{'field': '([a-z_]+)'", text))


def test_warehouse_fields_map_to_listed_observation_fields_exactly():
    fields = _observation_fields()
    assert fields
    assert set(package.WAREHOUSE_FIELDS.values()) <= fields


def test_warehouse_fields_as_built():
    assert package.WAREHOUSE_FIELDS == {
        "fair_value": "fair_value", "cost": "cost", "principal_amount": "principal_amount",
        "principal_amount_usd": "principal_amount_usd", "shares_held": "shares", "maturity_date": "maturity_date",
        "interest_rate": "interest_rate", "pik_rate": "pik_rate", "basis_spread": "spread",
        "interest_rate_kind": "interest_rate_kind", "principal_amount_currency": "principal_amount_currency",
        "principal_fx_rate_to_usd": "principal_fx_rate", "cost_currency": "cost_currency"}


# Fix round 1 ruling: a line sets only a field whose step int_position_value_before states a value before for.
EXCLUDED_BY_STEP = ["asset_category", "asset_class", "exposure_type", "index_classification", "issuer_category",
                    "instrument_type", "lien_position", "extracted_industry", "issuer_name", "instrument_description"]


def test_excluded_fields_are_the_steps_without_a_value_before():
    assert sorted(package.EXCLUDED_FIELDS) == sorted(EXCLUDED_BY_STEP)
    assert set(package.EXCLUDED_FIELDS.values()) == {
        "no value before is given for this step; the build checks the expected value in the step's own model"}


@pytest.mark.parametrize("field", EXCLUDED_BY_STEP)
def test_a_line_on_an_excluded_field_names_it_and_points_to_code_change(field):
    pkg = _fix()
    pkg["fix"]["lines"][0]["field"] = field
    errors = _errors(pkg)
    assert any(field in e and "code_change" in e for e in errors), errors


def test_the_correctable_steps_are_the_value_before_models():
    # the model's field CTE and this module's step set cannot drift apart
    text = (WAREHOUSE / "models" / "intermediate" / "agent" / "int_position_value_before.sql").read_text(encoding="utf-8")
    cte = re.search(r"with field as \((.*?)\n\)", text, re.S).group(1)
    steps = re.search(r"step in \(([^)]*)\)", cte).group(1)
    assert tuple(re.findall(r"'([a-z_]+)'", steps)) == package.VALUE_BEFORE_STEPS
    assert "layer_field <> ''" in cte
    assert "regexp_full_match('warehouse', store_pattern)" in cte


def test_every_qualifying_seed_row_is_mapped_or_excluded_with_a_reason():
    import csv
    with open(WAREHOUSE / "seeds" / "correction_field.csv", encoding="utf-8", newline="") as fh:
        rows = list(csv.DictReader(fh))
    qualifying = {r["correction_field"] for r in rows
                  if "warehouse" in r["store_pattern"].split("|") and r["step"] != "deferred" and r["layer_field"]}
    assert qualifying == set(package.WAREHOUSE_FIELDS) | set(package.EXCLUDED_FIELDS)
    assert not set(package.WAREHOUSE_FIELDS) & set(package.EXCLUDED_FIELDS)


def test_generator_actions_are_the_briefs():
    assert package.GENERATOR_ACTIONS == frozenset({
        "class_text", "rate_column", "rate_role", "rate_code", "rate_text_not_a_code", "rate_printed_wins", "label_split",
        "label_source", "block_layout", "footnote_status", "industry_heading", "industry_member", "industry_gics"})


# to_changes

def test_a_correction_row_holds_every_store_column():
    changes = package.to_changes(_fix(), cik="0000000001", report_dates={"A": "2026-03-31"}, batch_id="b1",
                                 finding_id="c:x", today="2026-12-18")
    (row,) = changes["corrections"]
    assert row == {
        "cik": "0000000001", "report_date": "2026-03-31", "accession": "A", "context_id": "c-1", "identifier": "",
        "field": "basis_spread", "value": "4.5", "value_unit": "", "expected_value": "0.5", "kind": "value",
        "store": "warehouse", "reason": "clearing b1 c:x", "evidence": "A row 40: S+450", "author": "clearing:b1",
        "date_added": "2026-12-18", "row_id": "", "add_group_id": "", "source_file": "0000000001.csv"}
    assert list(row) == corrections_store.COLUMNS
    assert changes["rule_entries"] == [] and changes["code_change"] is None


def test_a_line_with_via_becomes_no_correction_and_its_rule_entry_is_carried():
    pkg = _fix()
    pkg["fix"]["rule_entries"] = [dict(RULE)]
    pkg["fix"]["lines"].append(dict(LINE, context_id="c-2", via=0))
    changes = package.to_changes(pkg, cik="0000000001", report_dates={"A": "2026-03-31"}, batch_id="b1",
                                 finding_id="c:x", today="2026-12-18")
    assert [r["context_id"] for r in changes["corrections"]] == ["c-1"]
    assert changes["rule_entries"] == [RULE]


def test_to_changes_refuses_what_it_cannot_convert():
    with pytest.raises(ValueError, match="report date"):
        package.to_changes(_fix(), cik="0000000001", report_dates={}, batch_id="b1", finding_id="c:x", today="2026-12-18")
    with pytest.raises(ValueError, match="outcome"):
        package.to_changes(_close(), cik="0000000001", report_dates={"A": "2026-03-31"}, batch_id="b1", finding_id="c:x",
                           today="2026-12-18")
    with pytest.raises(ValueError, match="finding_id"):
        package.to_changes(_fix(), cik="0000000001", report_dates={"A": "2026-03-31"}, batch_id="b1", finding_id="c:y",
                           today="2026-12-18")


def test_printed_non_ascii_survives_into_the_row_and_the_files(tmp_path):
    inputs = _inputs(tmp_path)
    text = "Soci\u00e9t\u00e9 G\u00e9n\u00e9rale \u2013 S+450"
    pkg = _fix()
    pkg["fix"]["lines"][0].update(context_id="c-24", field="cost_currency", old="Soci\u00e9t\u00e9", new="Soci\u00e9t\u00e9 SA")
    pkg["fix"]["lines"][0]["quote"]["text"] = text
    pkg["fix"]["rule_entries"] = [dict(RULE, evidence="Row 40 prints " + text)]
    changes = package.to_changes(pkg, cik="0000000001", report_dates={"A": "2026-03-31"}, batch_id="b1",
                                 finding_id="c:x", today="2026-12-18")
    (row,) = changes["corrections"]
    assert row["evidence"] == "A row 40: " + text and row["expected_value"] == "Soci\u00e9t\u00e9"
    assert package.apply(changes, inputs, "0000000001") == ["corrections/0000000001.csv", "wrappers/0000000001.json"]
    loaded, _, _ = corrections_store.read_store(inputs / "corrections", ["0000000001"])
    (mine,) = [r for r in loaded if r["reason"] == "clearing b1 c:x"]
    assert (mine["value"], mine["evidence"]) == ("Soci\u00e9t\u00e9 SA", "A row 40: " + text)
    wrapper = json.loads((inputs / "wrappers" / "0000000001.json").read_text(encoding="utf-8"))
    assert wrapper["reading_rules"][-1]["evidence"] == "Row 40 prints " + text


# apply: rule entries, refusals

def test_apply_appends_rule_entries_to_the_wrapper_as_the_generators_write(tmp_path):
    inputs = _inputs(tmp_path)
    path = inputs / "wrappers" / "0000000001.json"
    raw = path.read_text(encoding="utf-8")
    old = json.loads(raw)
    changes = {"corrections": [], "rule_entries": [dict(RULE)], "code_change": None}
    assert package.apply(changes, inputs, "0000000001") == ["wrappers/0000000001.json"]
    new_raw = path.read_text(encoding="utf-8")
    wrapper = json.loads(new_raw)
    assert wrapper["reading_rules"] == old["reading_rules"] + [RULE]
    assert {k: v for k, v in wrapper.items() if k != "reading_rules"} == {k: v for k, v in old.items() if k != "reading_rules"}
    assert new_raw == json.dumps(wrapper, indent=2, ensure_ascii=raw.isascii()) + "\n"


def test_apply_writes_a_non_ascii_wrapper_unescaped(tmp_path):
    inputs = _inputs(tmp_path)
    path = inputs / "wrappers" / "0000000001.json"
    wrapper = json.loads(path.read_text(encoding="utf-8"))
    wrapper["note"] += " \u00e9"
    path.write_text(json.dumps(wrapper, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    package.apply({"corrections": [], "rule_entries": [dict(RULE)]}, inputs, "0000000001")
    assert " \u00e9" in path.read_text(encoding="utf-8")


def test_apply_with_nothing_changes_nothing(tmp_path):
    inputs = _inputs(tmp_path)
    assert package.apply({"corrections": [], "rule_entries": []}, inputs, "0000000001") == []


def test_apply_refuses_a_wrapper_the_loader_would_refuse(tmp_path):
    inputs = _inputs(tmp_path)
    before = (inputs / "wrappers" / "0000000001.json").read_bytes()
    with pytest.raises(LoadError, match="concept_namespace"):
        package.apply({"corrections": [], "rule_entries": [dict(RULE, concept_namespace="x")]}, inputs, "0000000001")
    assert (inputs / "wrappers" / "0000000001.json").read_bytes() == before


def test_apply_refuses_a_generator_action(tmp_path):
    inputs = _inputs(tmp_path)
    with pytest.raises(ValueError, match="generator"):
        package.apply({"corrections": [], "rule_entries": [dict(RULE, action="class_text")]}, inputs, "0000000001")


def _changes(**over):
    changes = package.to_changes(_fix(), cik="0000000001", report_dates={"A": "2026-03-31"}, batch_id="b1",
                                 finding_id="c:x", today="2026-12-18")
    changes["corrections"][0].update(over)
    return changes


def test_apply_refuses_another_funds_rows(tmp_path):
    inputs = _inputs(tmp_path)
    before = {p.name: p.read_bytes() for p in (inputs / "corrections").iterdir()}
    with pytest.raises(ValueError, match="another fund"):
        package.apply(_changes(cik="0000000002"), inputs, "0000000001")
    with pytest.raises(ValueError, match="another fund"):
        package.apply(_changes(source_file="0000000002.csv"), inputs, "0000000001")
    with pytest.raises(ValueError, match="another fund"):
        package.apply(_changes(), inputs, "0000000002")
    assert {p.name: p.read_bytes() for p in (inputs / "corrections").iterdir()} == before


def test_apply_refuses_a_wrapper_of_another_fund(tmp_path):
    inputs = _inputs(tmp_path)
    path = inputs / "wrappers" / "0000000001.json"
    wrapper = json.loads(path.read_text(encoding="utf-8"))
    wrapper["cik"] = "0000000002"
    path.write_text(json.dumps(wrapper, indent=2) + "\n", encoding="utf-8")
    with pytest.raises(ValueError, match="another fund"):
        package.apply({"corrections": [], "rule_entries": [dict(RULE)]}, inputs, "0000000001")


@pytest.mark.parametrize("cik", ["1", "../0000000001", "000000000a"])
def test_apply_refuses_a_cik_that_is_not_ten_digits(tmp_path, cik):
    with pytest.raises(ValueError, match="ten digits"):
        package.apply({"corrections": [], "rule_entries": []}, _inputs(tmp_path), cik)


def test_apply_refuses_a_second_warehouse_correction_of_the_same_field(tmp_path):
    inputs = _inputs(tmp_path)
    package.apply(_changes(), inputs, "0000000001")
    with pytest.raises(ValueError, match="already"):
        package.apply(_changes(value="5.0"), inputs, "0000000001")


def test_apply_refuses_a_row_the_store_would_refuse_and_leaves_the_file(tmp_path):
    inputs = _inputs(tmp_path)
    before = (inputs / "corrections" / "0000000001.csv").read_bytes()
    with pytest.raises(LoadError, match="a new correction needs expected_value"):
        package.apply(_changes(expected_value=""), inputs, "0000000001")
    assert (inputs / "corrections" / "0000000001.csv").read_bytes() == before


def test_apply_restores_the_corrections_file_when_the_write_fails(tmp_path, monkeypatch):
    inputs = _inputs(tmp_path)
    path = inputs / "corrections" / "0000000001.csv"
    before = path.read_bytes()

    def half_write(p, rows):
        Path(p).write_text("cik,report_date\n0000", encoding="utf-8")   # truncated part way
        raise OSError("disk full")
    monkeypatch.setattr(corrections_store, "write_fund", half_write)
    with pytest.raises(OSError, match="disk full"):
        package.apply(_changes(), inputs, "0000000001")
    assert path.read_bytes() == before


@pytest.mark.parametrize("name, sub", [("0000000001.csv", "corrections"), ("0000000001.json", "wrappers")])
def test_apply_refuses_a_file_that_leads_into_the_repository(tmp_path, monkeypatch, name, sub):
    inputs = _inputs(tmp_path)
    link = inputs / sub / name
    target = WAREHOUSE / sub / name
    link.unlink()
    try:
        os.symlink(target, link)
    except (OSError, NotImplementedError):   # no symlink right on this machine: make realpath say what a link would
        real = os.path.realpath

        def fake(p, *a, **k):
            return str(target) if os.path.normcase(os.path.abspath(p)) == os.path.normcase(str(link)) else real(p, *a, **k)
        monkeypatch.setattr(package.os.path, "realpath", fake)
    with pytest.raises(ValueError, match="repository"):
        package.apply({"corrections": [], "rule_entries": []}, inputs, "0000000001")


# fix round 1: ASCII digits, to_changes checks its input, size limits, whitespace, controls without load, finding_id

@pytest.mark.parametrize("cik", ["\u0660" * 10, "000000000\u0661"])
def test_a_cik_of_non_ascii_digits_is_refused(tmp_path, cik):
    with pytest.raises(ValueError, match="ten digits"):
        package.apply({"corrections": [], "rule_entries": []}, _inputs(tmp_path), cik)
    with pytest.raises(ValueError, match="ten digits"):
        package.to_changes(_fix(), cik=cik, report_dates={"A": "2026-03-31"}, batch_id="b1", finding_id="c:x",
                           today="2026-12-18")


def test_dates_of_non_ascii_digits_are_refused():
    pkg = _fix()
    pkg["fix"]["rule_entries"] = [dict(RULE, valid_from="\u0662\u0660\u0662\u0666-01-01")]
    _refused(pkg, "valid_from")
    with pytest.raises(ValueError, match="today"):
        package.to_changes(_fix(), cik="0000000001", report_dates={"A": "2026-03-31"}, batch_id="b1", finding_id="c:x",
                           today="\u0662\u0660\u0662\u0666-12-18")


def test_to_changes_validates_first_and_lists_the_errors():
    pkg = _fix()
    pkg["fix"]["lines"][0].update(field="coupon_type", old="")
    with pytest.raises(ValueError, match="package refused: .*field.*old"):
        package.to_changes(pkg, cik="0000000001", report_dates={"A": "2026-03-31"}, batch_id="b1", finding_id="c:x",
                           today="2026-12-18")


def test_to_changes_refuses_a_quote_of_another_filing():
    pkg = _fix()
    pkg["fix"]["lines"][0]["quote"]["accession"] = "Z"
    with pytest.raises(ValueError, match="quote accession Z"):
        package.to_changes(pkg, cik="0000000001", report_dates={"A": "2026-03-31"}, batch_id="b1", finding_id="c:x",
                           today="2026-12-18")
    # false positive: a quote from another filing of the same fund is fine
    changes = package.to_changes(pkg, cik="0000000001", report_dates={"A": "2026-03-31", "Z": "2025-12-31"}, batch_id="b1",
                                 finding_id="c:x", today="2026-12-18")
    assert changes["corrections"][0]["evidence"].startswith("Z row 40")


@pytest.mark.parametrize("date", ["2026-3-31", "", None, "2026-03-31 00:00:00"])
def test_to_changes_refuses_a_report_date_not_read_as_a_date(date):
    with pytest.raises(ValueError, match="YYYY-MM-DD"):
        package.to_changes(_fix(), cik="0000000001", report_dates={"A": date}, batch_id="b1", finding_id="c:x",
                           today="2026-12-18")


@pytest.mark.parametrize("path, limit", [
    (("fix", "lines", 0, "new"), 2000), (("fix", "lines", 0, "old"), 2000), (("fix", "lines", 0, "quote", "index"), 40),
    (("notes",), 20000), (("fix", "code_change"), 20000)])
def test_text_size_limits(path, limit):
    def put(n):
        pkg = _fix()
        node = pkg
        for k in path[:-1]:
            node = node[k]
        node[path[-1]] = "x" * n
        return pkg
    assert _errors(put(limit)) == []          # at the limit: accepted
    _refused(put(limit + 1), path[-1])


@pytest.mark.parametrize("key", ["accession", "context_id", "field"])
@pytest.mark.parametrize("pad", [" A", "A ", "\u00a0A"])
def test_leading_or_trailing_whitespace_is_refused(key, pad):
    pkg = _fix()
    value = pkg["fix"]["lines"][0][key]
    pkg["fix"]["lines"][0][key] = pad.replace("A", value)
    _refused(pkg, "whitespace")


def test_inner_spaces_are_not_whitespace_errors():
    pkg = _fix()
    pkg["fix"]["lines"][0]["context_id"] = "c 1"
    assert _errors(pkg) == []


@pytest.mark.parametrize("bad", ["\u0000", "\u007f", "\u0085", "a\nb"])
def test_validate_refuses_control_characters_without_load(bad):
    pkg = _fix()
    pkg["fix"]["lines"][0]["quote"]["text"] = "S+450" + bad
    _refused(pkg, "control character")


def test_validate_allows_a_line_break_in_notes():
    assert _errors(_fix(notes="one\ntwo")) == []


@pytest.mark.parametrize("finding", [{}, {"finding_id": None}, {"finding_id": ""}, None])
def test_a_finding_without_finding_id_is_refused(finding):
    pkg = _fix(finding_id=None)
    errors = package.validate(pkg, finding)
    assert any("finding_id" in e for e in errors), errors


@pytest.mark.parametrize("sub", ["corrections", "wrappers"])
def test_apply_refuses_inputs_inside_the_repositorys_store_folders(sub):
    with pytest.raises(ValueError, match="repository"):
        package.apply({"corrections": [], "rule_entries": []}, WAREHOUSE / sub, "0000000001")


def test_apply_accepts_an_inputs_folder_elsewhere_with_the_same_names(tmp_path):
    # false positive guard: folders named corrections and wrappers outside the repository's own are fine
    inputs = _inputs(tmp_path)
    assert package.apply(_changes(), inputs, "0000000001") == ["corrections/0000000001.csv"]


MODEL_LIBRARIES = {"claude_agent_sdk", "anthropic", "openai"}


def _model_imports(source):
    """Top-level names of model libraries that source imports: import statements (every name of a list), from-imports, and
    importlib.import_module / __import__ calls with a literal name."""
    found = set()
    for node in ast.walk(ast.parse(source)):
        names = []
        if isinstance(node, ast.Import):
            names = [a.name for a in node.names]
        elif isinstance(node, ast.ImportFrom) and node.module:
            names = [node.module]
        elif isinstance(node, ast.Call):
            func = node.func
            called = func.attr if isinstance(func, ast.Attribute) else func.id if isinstance(func, ast.Name) else ""
            if called in ("import_module", "__import__") and node.args and isinstance(node.args[0], ast.Constant) \
                    and isinstance(node.args[0].value, str):
                names = [node.args[0].value]
        found |= {n.split(".")[0] for n in names} & MODEL_LIBRARIES
    return found


@pytest.mark.parametrize("source, expected", [
    ("import os, anthropic", {"anthropic"}),
    ("from openai.types import x", {"openai"}),
    ("import importlib\nm = importlib.import_module('anthropic')", {"anthropic"}),
    ("__import__('claude_agent_sdk')", {"claude_agent_sdk"}),
    ("import os\n# anthropic is not imported\ntext = 'openai'", set()),   # false positive: a name in text is no import
])
def test_the_import_check_catches_every_form(source, expected):
    assert _model_imports(source) == expected


def test_nothing_in_clearing_imports_a_model_library():
    # the ledger's record script is guarded repo-wide by test_ledger.py::test_no_other_file_writes_the_store
    for path in (WAREHOUSE / "scripts" / "clearing").glob("*.py"):
        assert _model_imports(path.read_text(encoding="utf-8")) == set(), path.name
