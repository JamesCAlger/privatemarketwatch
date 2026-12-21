"""The signature test (slice 7 Part 2, plan Task 11): for each of the eight questions a yes case, a no case and an unmeasured case
(its key input missing answers yes), the three cases from past owner rulings, and the edges of question 3's printed-number match.
Every database is written under tmp_path."""
import copy
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from clearing import facts, settings, signature  # noqa: E402
import clearing_db  # noqa: E402

CIK = "0000000001"
DATE = "2026-03-31"
SETTINGS = settings.load()


# --- small builds ---------------------------------------------------------------------------------------------------------------

def _num(value):
    try:
        return float(value)
    except (TypeError, ValueError):
        return None


def build(path, spec):
    """A build database from a spec:
        fields     {(context_id, field): value | {"value", "status", "reason", "rule_id"}}  (published field table rows)
        published  {context_id: fair value}  (published rows; also the observation rows)
        dates      {context_id: report date}  (default DATE); accession A for every row unless accessions says otherwise
        cells      {context_id: [cell, ...]}  (the printed row, at row 40 + n)
        headings   {context_id: [text, ...]};  footnotes {context_id: [text, ...]}
        tags       {context_id: [(value_text, value_numeric, displayed_text or None), ...]}
        reads      {context_id: {field: (value_filed, printed_text)}}
        rules      [(rule_key, basis)];  text_rules [(rule_id, unsure_other)]
        unpublished_observation {context_id: fair value}  (observation rows that are not published)"""
    acc = spec.get("accessions", {})
    dates = spec.get("dates", {})
    rows = {}
    rows["int_observation_field"] = []
    for (ctx, fld), v in sorted(spec.get("fields", {}).items()):
        v = v if isinstance(v, dict) else {"value": v}
        value = v.get("value")
        rows["int_observation_field"].append(
            (acc.get(ctx, "A"), ctx, CIK, dates.get(ctx, DATE), fld, value, _num(value), None, v.get("status", "normalised"),
             v.get("reason"), v.get("rule_id"), None))
    observed = dict(spec.get("published", {}))
    observed.update(spec.get("unpublished_observation", {}))
    rows["int_observation"] = [(acc.get(c, "A"), c, CIK, dates.get(c, DATE), fv, "Issuer") for c, fv in sorted(observed.items())]
    rows["wh_fact_observation"] = [(acc.get(c, "A"), c, CIK, dates.get(c, DATE), fv)
                                   for c, fv in sorted(spec.get("published", {}).items())]
    rows["int_page_position"], rows["stg_filed_document_row"] = [], []
    for n, (ctx, cells) in enumerate(sorted(spec.get("cells", {}).items())):
        rows["int_page_position"].append((acc.get(ctx, "A"), ctx, 3, 40 + n))
        rows["stg_filed_document_row"].append((acc.get(ctx, "A"), 40 + n, 3, list(cells)))
    rows["int_position_heading"] = [(acc.get(c, "A"), c, 30 + i, t) for c, ts in spec.get("headings", {}).items()
                                    for i, t in enumerate(ts)]
    rows["int_position_footnote"], rows["int_footnote_printed"] = [], []
    for c, ts in spec.get("footnotes", {}).items():
        for i, t in enumerate(ts):
            key = f"A|{c}|{i}"
            rows["int_position_footnote"].append((acc.get(c, "A"), c, key))
            rows["int_footnote_printed"].append((acc.get(c, "A"), key, i + 1, t))
    rows["stg_filed_fact"], rows["stg_filed_fact_placement"] = [], []
    for c, tags in spec.get("tags", {}).items():
        for i, (text, number, displayed) in enumerate(tags):
            fid = f"f-{c}-{i}"
            rows["stg_filed_fact"].append((acc.get(c, "A"), fid, "us-gaap:X", c, "pure", text, number, "4"))
            if displayed is not None:
                rows["stg_filed_fact_placement"].append((acc.get(c, "A"), fid, displayed, "0"))
    rows["int_field_read"] = [(acc.get(c, "A"), c, f, vf, pt, "pure", "4") for c, fr in spec.get("reads", {}).items()
                              for f, (vf, pt) in fr.items()]
    rows["class_value_rule"] = list(spec.get("rules", []))
    rows["int_class_text_rule"] = list(spec.get("text_rules", []))
    return clearing_db.make(path, **rows)


def line(field, old, new, ctx="c-1", accession="A"):
    return {"accession": accession, "context_id": ctx, "field": field, "old": old, "new": new,
            "quote": {"accession": accession, "where": "row", "index": "40", "text": "x"}, "via": None}


def pkg_of(lines, code_change=None, rule_entries=(), notes="n"):
    return {"form_version": 1, "finding_id": "c:x", "outcome": "fix", "close": None, "notes": notes,
            "fix": {"lines": list(lines), "rule_entries": list(rule_entries), "code_change": code_change}}


def correction(ln, cik=CIK, source_file=None):
    return {"cik": cik, "report_date": DATE, "accession": ln["accession"], "context_id": ln["context_id"], "field": ln["field"],
            "value": ln["new"], "store": "warehouse", "source_file": source_file or f"{cik}.csv"}


def make_ctx(tmp_path, base, trial=None, *, lines=None, pkg=None, changes=None, changed_files=None, built=True, settings_over=None,
             rule_entries=(), code_change=None):
    """A SigContext over two builds: base, and trial = base with the spec keys of trial replaced (fields merged)."""
    tmp_path.mkdir(parents=True, exist_ok=True)
    trial_spec = copy.deepcopy(base)
    for k, v in (trial or {}).items():
        if k == "fields":
            for key, value in v.items():
                if value is DROP:
                    trial_spec["fields"].pop(key, None)
                else:
                    trial_spec["fields"][key] = value
        else:
            trial_spec[k] = v
    b = build(tmp_path / "base.duckdb", base)
    t = build(tmp_path / "trial.duckdb", trial_spec) if built else None
    lines = lines if lines is not None else []
    pkg = pkg if pkg is not None else pkg_of(lines, code_change=code_change, rule_entries=rule_entries)
    if changes is None:
        changes = {"corrections": [correction(ln) for ln in lines], "rule_entries": list(rule_entries),
                   "code_change": code_change}
    files = changed_files if changed_files is not None else ([f"corrections/{CIK}.csv"] if lines else [])
    s = dict(SETTINGS)
    s.update(settings_over or {})
    return signature.SigContext(pkg=pkg, changes=changes, changed_files=files, cik=CIK, base_db=b, trial_db=t, settings=s)


DROP = object()


def answers(ctx):
    return {a["question"].split()[0]: a for a in signature.signature_test(ctx)["answers"]}


# --- the base cases ------------------------------------------------------------------------------------------------------------

def apollo():
    """Apollo HealthEdge form: c-1 spread 0.5 (filed tag 0.005), printed S+450; fair value 1 of a fund of 1,000."""
    return {
        "fields": {("c-1", "spread"): "0.5", ("c-1", "fair_value"): "1.0", ("c-9", "fair_value"): "999.0"},
        "published": {"c-1": 1.0, "c-9": 999.0},
        "cells": {"c-1": ["HealthEdge", "First lien", "S+450"], "c-9": ["Big Co", "First lien", "999"]},
        "tags": {"c-1": [("0.005", 0.005, None)]},
        "reads": {"c-1": {"spread": ("0.005", None)}},
    }


APOLLO_LINE = line("basis_spread", "0.5", "4.5")


def apollo_ctx(tmp_path, trial_fields=None, **kw):
    fields = {("c-1", "spread"): "4.5"}
    fields.update(trial_fields or {})
    kw.setdefault("lines", [APOLLO_LINE])
    return make_ctx(tmp_path, apollo(), {"fields": fields}, **kw)


# --- the three cases from past rulings (spec 3.1) ---------------------------------------------------------------------------------

def test_r2a_r3a_all_in_rate_set_from_the_pik_rate_needs_the_owner_by_question_5(tmp_path):
    base = {
        "fields": {("c-1", "interest_rate"): "11.0", ("c-1", "pik_rate"): "12.5", ("c-1", "fair_value"): "1.0",
                   ("c-9", "fair_value"): "999.0"},
        "published": {"c-1": 1.0, "c-9": 999.0},
        "cells": {"c-1": ["Acme", "PIK 12.50%", "11.00%"]},
        "reads": {"c-1": {"interest_rate_tag": ("0.11", "11.00%"), "pik_rate": ("0.125", "PIK 12.50%")}},
    }
    ctx = make_ctx(tmp_path, base, {"fields": {("c-1", "interest_rate"): "12.5"}},
                   lines=[line("interest_rate", "11.0", "12.5")])
    got = answers(ctx)
    assert got["Q5"]["answer"] is True
    assert got["Q5"]["evidence"]["filled_from"][0]["equals_baseline_of"] == ["pik_rate"]
    assert got["Q3"]["answer"] is False  # 12.5 is printed on the row
    assert signature.signature_test(ctx)["needs_owner"] is True


def test_r1_r4_principal_emptied_needs_the_owner_by_question_4(tmp_path):
    base = {
        "fields": {("c-1", "principal_amount"): "1000000.0", ("c-1", "fair_value"): "1.0", ("c-9", "fair_value"): "999.0"},
        "published": {"c-1": 1.0, "c-9": 999.0},
        "cells": {"c-1": ["Acme", "1,000"]},
        "reads": {"c-1": {"principal_amount": ("1000000", "1,000")}},
    }
    ctx = make_ctx(tmp_path, base, {"fields": {("c-1", "principal_amount"): None}},
                   lines=[line("principal_amount", "1000000", "")])
    got = answers(ctx)
    assert got["Q4"]["answer"] is True
    assert got["Q4"]["evidence"]["emptied_filed_or_printed"][0]["value_filed"] == "1000000"
    assert signature.signature_test(ctx)["needs_owner"] is True


def test_reading_a_spread_a_column_prints_one_fund_needs_no_signature(tmp_path):
    ctx = apollo_ctx(tmp_path)
    sig = signature.signature_test(ctx)
    assert {a["question"].split()[0]: a["answer"] for a in sig["answers"]} == {f"Q{i}": False for i in range(1, 9)}, sig
    assert sig["needs_owner"] is False


# --- Q1 ---------------------------------------------------------------------------------------------------------------------------

def test_q1_yes_on_a_code_change(tmp_path):
    ctx = apollo_ctx(tmp_path, code_change="change macro x")
    assert signature.q1_changes_code(ctx)["answer"] is True


def test_q1_yes_on_a_changed_file_outside_the_funds_two(tmp_path):
    ctx = apollo_ctx(tmp_path, changed_files=[f"corrections/{CIK}.csv", "models/x.sql"])
    got = signature.q1_changes_code(ctx)
    assert got["answer"] is True
    assert got["evidence"]["outside_the_funds_two_files"] == ["models/x.sql"]


def test_q1_no_on_the_funds_corrections_and_wrapper(tmp_path):
    ctx = apollo_ctx(tmp_path, changed_files=[f"corrections/{CIK}.csv", f"wrappers/{CIK}.json"])
    got = signature.q1_changes_code(ctx)
    assert got["answer"] is False and got["evidence"]["rule_entries"] == 0


def test_q1_evidence_counts_the_rule_entries(tmp_path):
    ctx = apollo_ctx(tmp_path, rule_entries=[{"rule": "x", "accession": "A"}, {"rule": "y", "accession": "A"}],
                     changed_files=[f"corrections/{CIK}.csv", f"wrappers/{CIK}.json"])
    got = signature.q1_changes_code(ctx)
    assert got["answer"] is False and got["evidence"]["rule_entries"] == 2


def test_q1_unmeasured_without_changes_or_changed_files(tmp_path):
    ctx = apollo_ctx(tmp_path)
    ctx.changes = None
    got = signature.q1_changes_code(ctx)
    assert got["answer"] is True and "unmeasured" in got["evidence"]
    ctx = apollo_ctx(tmp_path / "2", changed_files=[])
    got = signature.q1_changes_code(ctx)
    assert got["answer"] is True and "unmeasured" in got["evidence"]


# --- Q2 ---------------------------------------------------------------------------------------------------------------------------

def test_q2_yes_on_a_file_shared_by_all_funds(tmp_path):
    ctx = apollo_ctx(tmp_path, changed_files=["scripts/text/class_vocabulary.csv"])
    assert signature.q2_other_funds(ctx)["answer"] is True


def test_q2_yes_on_another_funds_file(tmp_path):
    ctx = apollo_ctx(tmp_path, changed_files=["corrections/0000000002.csv"])
    assert signature.q2_other_funds(ctx)["answer"] is True


def test_q2_yes_on_a_correction_row_of_another_fund(tmp_path):
    ctx = apollo_ctx(tmp_path)
    ctx.changes["corrections"][0]["cik"] = "0000000002"
    got = signature.q2_other_funds(ctx)
    assert got["answer"] is True and any("fund 0000000002" in r for r in got["evidence"]["reasons"])


def test_q2_yes_on_a_rule_entry_of_another_funds_filing_or_cik(tmp_path):
    entry = {"action": "a", "target": "t", "evidence": "e", "valid_from": "2026-01-01", "accession": "Z"}
    ctx = apollo_ctx(tmp_path, rule_entries=[entry], changed_files=[f"wrappers/{CIK}.json"])
    assert signature.q2_other_funds(ctx)["answer"] is True
    entry = {"action": "a", "target": "t", "evidence": "as for 0000000002", "valid_from": "2026-01-01", "accession": "A"}
    ctx = apollo_ctx(tmp_path / "2", rule_entries=[entry], changed_files=[f"wrappers/{CIK}.json"])
    assert signature.q2_other_funds(ctx)["answer"] is True


def test_q2_no_on_the_funds_own_rule_entry(tmp_path):
    entry = {"action": "a", "target": "t", "evidence": f"fund {CIK}", "valid_from": "2026-01-01", "accession": "A"}
    ctx = apollo_ctx(tmp_path, rule_entries=[entry], changed_files=[f"corrections/{CIK}.csv", f"wrappers/{CIK}.json"])
    assert signature.q2_other_funds(ctx)["answer"] is False


def test_q2_unmeasured_without_changes(tmp_path):
    ctx = apollo_ctx(tmp_path)
    ctx.changes = None
    got = signature.q2_other_funds(ctx)
    assert got["answer"] is True and "unmeasured" in got["evidence"]


# --- Q3 ---------------------------------------------------------------------------------------------------------------------------

def test_q3_yes_on_a_spread_not_printed(tmp_path):
    ctx = apollo_ctx(tmp_path, trial_fields={("c-1", "spread"): "4.75"})
    got = signature.q3_not_printed(ctx)
    assert got["answer"] is True and got["evidence"]["not_printed"][0]["value"] == 4.75


def test_q3_no_on_a_value_from_a_heading_footnote_or_exact_tag(tmp_path):
    base = apollo()
    base["cells"]["c-1"] = ["HealthEdge"]
    base["headings"] = {"c-1": ["First lien, spread 4.50%"]}
    assert signature.q3_not_printed(make_ctx(tmp_path, base, {"fields": {("c-1", "spread"): "4.5"}},
                                             lines=[APOLLO_LINE]))["answer"] is False
    base = apollo()
    base["cells"]["c-1"] = ["HealthEdge"]
    base["footnotes"] = {"c-1": ["The margin is 450 basis points."]}
    assert signature.q3_not_printed(make_ctx(tmp_path / "2", base, {"fields": {("c-1", "spread"): "4.5"}},
                                             lines=[APOLLO_LINE]))["answer"] is False
    base = apollo()
    base["cells"]["c-1"] = ["HealthEdge"]
    base["tags"] = {"c-1": [("0.045", 0.045, None)]}
    assert signature.q3_not_printed(make_ctx(tmp_path / "3", base, {"fields": {("c-1", "spread"): "4.5"}},
                                             lines=[APOLLO_LINE]))["answer"] is False


def test_q3_an_exact_tag_has_no_half_unit(tmp_path):
    # the tag 0.005 times 1000 is 5; 4.75 is within half a unit of a PRINTED 0.005 but a tag is exact: not printed
    base = apollo()
    base["cells"]["c-1"] = ["HealthEdge"]
    got = signature.q3_not_printed(make_ctx(tmp_path, base, {"fields": {("c-1", "spread"): "4.75"}}, lines=[APOLLO_LINE]))
    assert got["answer"] is True


def test_q3_text_values_are_matched_with_spaces_and_case_normalised(tmp_path):
    base = apollo()
    base["fields"][("c-1", "issuer")] = "Health Edge"
    base["cells"]["c-1"] = ["HealthEdge   SOFTWARE  Inc", "First lien", "S+450"]
    got = signature.q3_not_printed(make_ctx(tmp_path, base, {"fields": {("c-1", "issuer"): "healthedge software inc"}}))
    assert got["answer"] is False
    got = signature.q3_not_printed(make_ctx(tmp_path / "2", base, {"fields": {("c-1", "issuer"): "Other Name"}}))
    assert got["answer"] is True


def test_q3_unmeasured_on_a_row_with_no_printed_row(tmp_path):
    base = apollo()
    base["cells"].pop("c-1")
    got = signature.q3_not_printed(make_ctx(tmp_path, base, {"fields": {("c-1", "spread"): "4.5"}}, lines=[APOLLO_LINE]))
    assert got["answer"] is True and got["evidence"]["unmeasured"][0]["why"] == "the row has no printed row"


def test_q3_to_q8_unmeasured_without_a_trial_database(tmp_path):
    ctx = apollo_ctx(tmp_path, built=False)
    got = answers(ctx)
    for q in ("Q3", "Q4", "Q5", "Q6", "Q7", "Q8"):
        assert got[q]["answer"] is True and "trial build failed" in got[q]["evidence"]["unmeasured"], q


def test_questions_3_to_8_unmeasured_when_nothing_changed(tmp_path):
    ctx = make_ctx(tmp_path, apollo(), {}, lines=[APOLLO_LINE])
    got = answers(ctx)
    for q in ("Q3", "Q4", "Q5", "Q7", "Q8"):
        assert got[q]["answer"] is True and "no published field changed" in got[q]["evidence"]["unmeasured"], q


# --- Q3 printed-number edges (amendment 3; the given code is not changed) -------------------------------------------------------

@pytest.mark.parametrize("texts, value", [
    (["1,250"], 1250000.0),          # printed in thousands
    (["4.50%"], 4.5),                # a percent as printed
    (["4.50%"], 0.045),              # a percent as a fraction
    (["(1,250)"], -1250.0),          # a negative in parentheses
    (["(1,250)"], -1250000.0),       # the same in thousands
    (["S+450"], 4.5),                # basis points as a percent
])
def test_is_printed_number_edges(texts, value):
    assert signature.is_printed_number(value, texts) is True


@pytest.mark.parametrize("texts, value", [
    (["4.50%"], 4.6),
    (["(1,250)"], 1250.0),           # the sign is kept
    (["S+450"], 4.75),
])
def test_is_printed_number_refuses(texts, value):
    assert signature.is_printed_number(value, texts) is False


@pytest.mark.parametrize("texts, value", [
    (["0.005"], 5.0),                # a tag-style 0.005 in a thousands column: 5, exact
    (["5"], 5.4),                    # a whole number matches within half its last digit
    (["1,250"], 1250000.0),          # thousands: exactly the printed number times the scale
    (["1"], 1000000.0),              # millions
])
def test_q3_true_matches_still_printed(texts, value):
    assert signature.is_printed_number(value, texts) is True


@pytest.mark.parametrize("texts, value", [
    (["0.005"], 4.75),               # the half unit is 0.0005, not 0.0005 times 1000
    (["0.005"], 4.5),
    (["1"], 1400000.0),              # half a printed unit of "1" is 0.5, not 0.5 million
    (["1"], 600000.0),
    (["12"], 11600.0),               # 12 thousand is 12,000; 11,600 is 400 away
    (["1,250"], 1250400.0),          # 400 away from 1,250,000 is not within 0.5
    (["2030-01-31"], 2030400.0),     # the year of a printed date is not an amount
    (["2030-01-31"], 2030.0),
    (["2030-01-31"], -31.0),         # nor is a date's day
    (["January 31, 2030"], 31000.0),
    (["01/31/2030"], 31.0),
])
def test_q3_decision_23_false_matches_now_answer_not_printed(texts, value):
    """Decision 23: half a printed unit is half the last printed digit as printed, not multiplied by the scale; dates are not
    amounts. These were false matches under the plan's code (they answered 'printed', so no owner signature); now they answer
    'not printed' (yes, the owner signs)."""
    assert signature.is_printed_number(value, texts) is False


def test_q3_a_date_does_not_hide_the_other_numbers_of_the_cell():
    assert signature.is_printed_number(4.5, ["S+450 matures 2030-01-31"]) is True
    assert signature.is_printed_number(1250.0, ["1,250 due 01/31/2030"]) is True


def test_q3_the_looser_match_is_kept_for_question_4_only():
    assert signature.is_printed_number_loose(11600.0, ["12"]) is True
    assert signature.is_printed_number(11600.0, ["12"]) is False


def test_q3_yes_on_a_value_only_the_old_half_unit_matched(tmp_path):
    base = apollo()
    base["cells"]["c-1"] = ["HealthEdge", "12"]
    base["tags"] = {}
    base["reads"] = {"c-1": {"spread": (None, None)}}
    ctx = make_ctx(tmp_path, base, {"fields": {("c-1", "spread"): "11600"}}, lines=[APOLLO_LINE])
    assert signature.q3_not_printed(ctx)["answer"] is True


def test_q3_no_on_an_exact_multiple_in_a_thousands_column(tmp_path):
    base = apollo()
    base["fields"][("c-1", "principal_amount")] = "1.0"
    base["cells"]["c-1"] = ["HealthEdge", "1,250"]
    ctx = make_ctx(tmp_path, base, {"fields": {("c-1", "principal_amount"): "1250000"}},
                   lines=[line("principal_amount", "1.0", "1250000")])
    assert signature.q3_not_printed(ctx)["answer"] is False


BOTH_RATES = "11.00% (12.50% PIK)"


def _both_rates_base(interest_rate="11.0", tag=("0.11", BOTH_RATES), extra=None):
    fields = {("c-1", "interest_rate"): interest_rate, ("c-1", "pik_rate"): "12.5", ("c-1", "fair_value"): "1.0",
              ("c-9", "fair_value"): "999.0"}
    fields.update(extra or {})
    return {
        "fields": fields,
        "published": {"c-1": 1.0, "c-9": 999.0},
        "cells": {"c-1": ["Acme", BOTH_RATES]},
        "reads": {"c-1": {"interest_rate_tag": tag, "pik_rate": ("0.125", "12.50% PIK")}},
    }


def test_q5_a_cell_holding_both_rates_the_all_in_rate_set_from_the_pik_rate_needs_the_owner(tmp_path):
    """Owner ruling 2026-12-21 (account item 5; it was a known gap pinned the other way): when the field's own printed text is one
    cell holding both rates ("11.00% (12.50% PIK)"), only the number at the field's own place (11.00, the one its filed 0.11
    reads as) shows a value for the all-in rate. The error 'all-in rate set from the PIK rate' (12.5) now answers yes on question
    5 and needs the owner. Question 3 still answers no: 12.5 is printed on the row."""
    ctx = make_ctx(tmp_path, _both_rates_base(), {"fields": {("c-1", "interest_rate"): "12.5"}},
                   lines=[line("interest_rate", "11.0", "12.5")])
    got = answers(ctx)
    assert got["Q3"]["answer"] is False
    assert got["Q5"]["answer"] is True
    hit = got["Q5"]["evidence"]["filled_from"][0]
    assert hit["equals_baseline_of"] == ["pik_rate"] and hit["own_place"] == ["11.00"]
    assert signature.signature_test(ctx)["needs_owner"] is True


def test_q5_a_cell_holding_both_rates_the_all_in_rate_set_from_the_all_in_number_answers_no(tmp_path):
    """False-positive case: the all-in rate set to 11.0, the number at its own place in the same cell, answers no on question 5,
    though 11.0 is also another field's value on the row (the cash leg)."""
    base = _both_rates_base(interest_rate="10.0", extra={("c-1", "interest_rate_cash"): "11.0"})
    got = signature.q5_other_field(make_ctx(tmp_path, base, {"fields": {("c-1", "interest_rate"): "11.0"}},
                                            lines=[line("interest_rate", "10.0", "11.0")]))
    assert got["answer"] is False and got["evidence"]["filled_from"] == []


def test_q5_a_cell_holding_both_rates_with_no_filed_value_cannot_place_the_field_and_answers_yes(tmp_path):
    """Never no on what could not be measured: with no filed value the field's own number in a two-number cell is not known."""
    base = _both_rates_base(interest_rate="10.0", tag=(None, BOTH_RATES), extra={("c-1", "interest_rate_cash"): "11.0"})
    got = signature.q5_other_field(make_ctx(tmp_path, base, {"fields": {("c-1", "interest_rate"): "11.0"}},
                                            lines=[line("interest_rate", "10.0", "11.0")]))
    assert got["answer"] is True and got["evidence"]["filled_from"][0]["own_place"] == []


@pytest.mark.parametrize("printed, filed, want", [
    (BOTH_RATES, 0.11, ["11.00"]),
    (BOTH_RATES, 0.125, ["(12.50"]),
    (BOTH_RATES, None, []),
    (BOTH_RATES, 0.2, []),
    ("12.50%", None, ["12.50%"]),
    ("12.50% due 01/31/2030", None, ["12.50% due 01/31/2030"]),
    ("", 0.11, []),
    (None, 0.11, []),
])
def test_q5_own_place(printed, filed, want):
    assert signature.own_place(printed, filed) == want

# --- amendment 2: status-only changes ---------------------------------------------------------------------------------------------

def test_a_status_only_change_has_no_new_value_for_questions_3_to_5(tmp_path):
    base = apollo()
    base["fields"][("c-1", "principal_amount_currency")] = {"value": "USD", "status": "normalised"}
    trial = {"fields": {("c-1", "spread"): "4.5", ("c-1", "principal_amount_currency"): {"value": "USD", "status": "corrected"}}}
    ctx = make_ctx(tmp_path, base, trial, lines=[APOLLO_LINE])
    for fn in (signature.q3_not_printed, signature.q4_empties_filed, signature.q5_other_field):
        got = fn(ctx)
        assert got["answer"] is False, fn.__name__
        assert got["evidence"]["status_only"] == [["A", "c-1", "principal_amount_currency"]], fn.__name__


def test_a_status_only_change_still_counts_for_question_8(tmp_path):
    base = apollo()
    base["fields"][("c-9", "fair_value_currency")] = {"value": "USD", "status": "normalised"}
    trial = {"fields": {("c-1", "spread"): "4.5", ("c-9", "fair_value_currency"): {"value": "USD", "status": "corrected"}}}
    got = signature.q8_large_share(make_ctx(tmp_path, base, trial, lines=[APOLLO_LINE]))
    assert got["answer"] is True  # c-9 is 999 of 1,000


# --- Q4 ---------------------------------------------------------------------------------------------------------------------------

def test_q4_no_on_emptying_a_value_nothing_filed_or_printed(tmp_path):
    base = apollo()
    base["fields"][("c-1", "pik_rate")] = "2.0"
    base["reads"]["c-1"]["pik_rate"] = (None, "")
    got = signature.q4_empties_filed(make_ctx(tmp_path, base, {"fields": {("c-1", "pik_rate"): None}}))
    assert got["answer"] is False and got["evidence"]["emptied_not_filed"]


def test_q4_yes_on_emptying_a_printed_value(tmp_path):
    base = apollo()
    base["fields"][("c-1", "pik_rate")] = "2.0"
    base["reads"]["c-1"]["pik_rate"] = (None, "PIK 2.00%")
    assert signature.q4_empties_filed(make_ctx(tmp_path, base, {"fields": {("c-1", "pik_rate"): None}}))["answer"] is True


def test_q4_yes_on_emptying_a_value_printed_on_the_row_with_an_empty_read(tmp_path):
    base = apollo()
    base["fields"][("c-1", "pik_rate")] = "2.0"
    base["reads"]["c-1"]["pik_rate"] = (None, "")
    base["cells"]["c-1"] = ["HealthEdge", "First lien", "S+450", "PIK 2.00%"]
    got = signature.q4_empties_filed(make_ctx(tmp_path, base, {"fields": {("c-1", "pik_rate"): None}}))
    assert got["answer"] is True and got["evidence"]["emptied_filed_or_printed"][0]["printed_on_the_row"] is True


def test_q4_unmeasured_when_the_field_has_no_read(tmp_path):
    base = apollo()
    base["fields"][("c-1", "pik_rate")] = "2.0"
    got = signature.q4_empties_filed(make_ctx(tmp_path, base, {"fields": {("c-1", "pik_rate"): None}}))
    assert got["answer"] is True and got["evidence"]["unmeasured"][0]["why"] == "the field has no read on its row"


def test_q4_no_on_a_new_value(tmp_path):
    assert signature.q4_empties_filed(apollo_ctx(tmp_path))["answer"] is False


# --- Q5 ---------------------------------------------------------------------------------------------------------------------------

def test_q5_no_when_the_fields_own_read_shows_the_value(tmp_path):
    base = {
        "fields": {("c-1", "interest_rate"): "11.0", ("c-1", "pik_rate"): "12.5", ("c-1", "fair_value"): "1.0"},
        "published": {"c-1": 1.0},
        "cells": {"c-1": ["Acme", "PIK 12.50%", "12.50%"]},
        "reads": {"c-1": {"interest_rate_tag": ("0.125", "12.50%"), "pik_rate": ("0.125", "PIK 12.50%")}},
    }
    got = signature.q5_other_field(make_ctx(tmp_path, base, {"fields": {("c-1", "interest_rate"): "12.5"}}))
    assert got["answer"] is False


def test_q5_yes_when_the_field_has_no_read_of_its_own(tmp_path):
    base = apollo()
    base["fields"][("c-1", "pik_rate")] = "4.5"
    got = signature.q5_other_field(make_ctx(tmp_path, base, {"fields": {("c-1", "spread"): "4.5"}}, lines=[APOLLO_LINE]))
    # the spread's own read (filed 0.005, no printed text) does not show 4.5
    assert got["answer"] is True and got["evidence"]["filled_from"][0]["equals_baseline_of"] == ["pik_rate"]


def test_q5_unmeasured_on_a_row_with_no_baseline_field(tmp_path):
    base = apollo()
    trial = {"fields": {("c-1", "spread"): "4.5", ("c-5", "spread"): "3.0"}, "published": {"c-1": 1.0, "c-9": 999.0, "c-5": 0.0}}
    got = signature.q5_other_field(make_ctx(tmp_path, base, trial, lines=[APOLLO_LINE]))
    assert got["answer"] is True and got["evidence"]["unmeasured"][0]["key"] == ["A", "c-5", "spread"]


# --- Q6 ---------------------------------------------------------------------------------------------------------------------------

def test_q6_yes_on_a_removed_published_key(tmp_path):
    ctx = make_ctx(tmp_path, apollo(), {"fields": {("c-1", "spread"): "4.5"}, "published": {"c-1": 1.0}}, lines=[APOLLO_LINE])
    got = signature.q6_published_moved(ctx)
    assert got["answer"] is True and got["evidence"]["removed"] == {"keys": [["A", "c-9"]], "total": 1}


def test_q6_yes_on_a_fair_value_moved_by_one(tmp_path):
    ctx = make_ctx(tmp_path, apollo(), {"fields": {("c-1", "spread"): "4.5"}, "published": {"c-1": 1.0, "c-9": 998.0}},
                   lines=[APOLLO_LINE])
    got = signature.q6_published_moved(ctx)
    assert got["answer"] is True and got["evidence"]["fair_value_moved"][0]["moved"] == pytest.approx(-1.0)


def test_q6_no_within_the_tolerance_and_the_tolerance_comes_from_settings(tmp_path):
    trial = {"fields": {("c-1", "spread"): "4.5"}, "published": {"c-1": 1.0, "c-9": 999.004}}
    assert signature.q6_published_moved(make_ctx(tmp_path, apollo(), trial, lines=[APOLLO_LINE]))["answer"] is False
    got = signature.q6_published_moved(make_ctx(tmp_path / "2", apollo(), trial, lines=[APOLLO_LINE],
                                                settings_over={"fund_value_tolerance": 0.001}))
    assert got["answer"] is True


def test_q6_caps_the_listed_keys_with_their_total(tmp_path):
    base = apollo()
    base["published"].update({f"x-{i:02d}": 0.0 for i in range(25)})
    trial = {"fields": {("c-1", "spread"): "4.5"}, "published": {"c-1": 1.0, "c-9": 999.0}}
    got = signature.q6_published_moved(make_ctx(tmp_path, base, trial, lines=[APOLLO_LINE]))
    assert got["evidence"]["removed"]["total"] == 25 and len(got["evidence"]["removed"]["keys"]) == 20


def test_q6_unmeasured_when_the_baseline_publishes_nothing_or_the_setting_is_missing(tmp_path):
    base = apollo()
    base["published"] = {}
    got = signature.q6_published_moved(make_ctx(tmp_path, base, {"fields": {("c-1", "spread"): "4.5"}}, lines=[APOLLO_LINE]))
    assert got["answer"] is True and "publishes no row" in got["evidence"]["unmeasured"]
    ctx = apollo_ctx(tmp_path / "2")
    ctx.settings = {k: v for k, v in ctx.settings.items() if k != "fund_value_tolerance"}
    got = signature.q6_published_moved(ctx)
    assert got["answer"] is True and "fund_value_tolerance" in got["evidence"]["unmeasured"]


# --- Q7 ---------------------------------------------------------------------------------------------------------------------------

def test_q7_yes_on_a_rule_marked_unsure(tmp_path):
    base = apollo()
    base["rules"] = [("R1a_unsure_basis", "unsure")]
    trial = {"fields": {("c-1", "spread"): {"value": "4.5", "rule_id": "R1a_unsure_basis"}}}
    got = signature.q7_unsure(make_ctx(tmp_path, base, trial, lines=[APOLLO_LINE]))
    assert got["answer"] is True and got["evidence"]["unsure_rules"][0]["rules"] == ["R1a_unsure_basis"]


def test_q7_reads_each_rule_of_a_joined_rule_id_and_a_class_text_rule(tmp_path):
    base = apollo()
    base["text_rules"] = [("ct9", "other text")]
    trial = {"fields": {("c-1", "spread"): {"value": "4.5", "rule_id": "f1;ct9"}}}
    assert signature.q7_unsure(make_ctx(tmp_path, base, trial, lines=[APOLLO_LINE]))["answer"] is True


def test_q7_no_on_a_signed_rule(tmp_path):
    base = apollo()
    base["rules"] = [("R1a", "signed")]
    trial = {"fields": {("c-1", "spread"): {"value": "4.5", "rule_id": "R1a"}}}
    assert signature.q7_unsure(make_ctx(tmp_path, base, trial, lines=[APOLLO_LINE]))["answer"] is False


def test_q7_yes_on_a_class_reason_unsure(tmp_path):
    base = apollo()
    base["fields"][("c-1", "asset_category")] = "LOAN"
    trial = {"fields": {("c-1", "spread"): "4.5",
                        ("c-1", "asset_category"): {"value": "OTHER", "reason": "class_basis_unsure_rule"}}}
    got = signature.q7_unsure(make_ctx(tmp_path, base, trial, lines=[APOLLO_LINE]))
    assert got["answer"] is True and got["evidence"]["unsure_reasons"][0]["key"] == ["A", "c-1", "asset_category"]


def test_q7_yes_when_the_package_cites_an_unsure_ruling(tmp_path):
    ctx = apollo_ctx(tmp_path, settings_over={"unsure_rulings": ["OR-17"]})
    ctx.pkg["notes"] = "as the owner ruled in OR-17"
    got = signature.q7_unsure(ctx)
    assert got["answer"] is True and got["evidence"]["cited_unsure_rulings"] == ["OR-17"]
    ctx.pkg["notes"] = "as the owner ruled in OR-170"
    assert signature.q7_unsure(ctx)["answer"] is False


def test_q7_unmeasured_without_the_setting_or_on_a_changed_row_gone_from_the_trial(tmp_path):
    ctx = apollo_ctx(tmp_path)
    ctx.settings = {k: v for k, v in ctx.settings.items() if k != "unsure_rulings"}
    assert "unsure_rulings" in signature.q7_unsure(ctx)["evidence"]["unmeasured"]
    ctx = make_ctx(tmp_path / "2", apollo(), {"fields": {("c-1", "spread"): DROP, ("c-1", "fair_value"): DROP}},
                   lines=[APOLLO_LINE])
    got = signature.q7_unsure(ctx)
    assert got["answer"] is True and got["evidence"]["unmeasured"][0]["key"] == ["A", "c-1"]


# --- Q8 ---------------------------------------------------------------------------------------------------------------------------

def _share_case(tmp_path, fv, **kw):
    base = apollo()
    base["fields"][("c-1", "fair_value")] = str(fv)
    base["fields"][("c-9", "fair_value")] = str(1000.0 - fv)
    base["published"] = {"c-1": float(fv), "c-9": 1000.0 - fv}
    return signature.q8_large_share(make_ctx(tmp_path, base, {"fields": {("c-1", "spread"): "4.5"}}, lines=[APOLLO_LINE], **kw))


def test_q8_yes_at_60_of_1000_no_at_40(tmp_path):
    got = _share_case(tmp_path / "60", 60)
    assert got["answer"] is True and got["evidence"]["shares"][0]["share"] == pytest.approx(0.06)
    assert _share_case(tmp_path / "40", 40)["answer"] is False


def test_q8_the_threshold_comes_from_settings(tmp_path):
    assert _share_case(tmp_path, 40, settings_over={"signature_fair_value_share": 0.03})["answer"] is True


def test_q8_unmeasured_without_the_setting_a_baseline_fair_value_or_a_fund_total(tmp_path):
    ctx = apollo_ctx(tmp_path)
    ctx.settings = {k: v for k, v in ctx.settings.items() if k != "signature_fair_value_share"}
    assert signature.q8_large_share(ctx)["answer"] is True
    # a changed row the baseline does not hold (added in the trial)
    trial = {"fields": {("c-1", "spread"): "4.5", ("c-5", "spread"): "3.0"}, "published": {"c-1": 1.0, "c-9": 999.0, "c-5": 0.0}}
    got = signature.q8_large_share(make_ctx(tmp_path / "2", apollo(), trial, lines=[APOLLO_LINE]))
    assert got["answer"] is True and got["evidence"]["unmeasured"][0]["key"] == ["A", "c-5"]
    # a fund with no published fair value at its latest date in the baseline
    base = apollo()
    base["published"] = {}
    base["unpublished_observation"] = {"c-1": 1.0, "c-9": 999.0}
    got = signature.q8_large_share(make_ctx(tmp_path / "3", base, {"fields": {("c-1", "spread"): "4.5"}}, lines=[APOLLO_LINE]))
    assert got["answer"] is True and "no fair value" in got["evidence"]["unmeasured"]


def test_q8_uses_the_baselines_latest_date(tmp_path):
    # an older row worth 60 of 1,000 at its own date: the plan's measure (latest date) says 0; this module also checks own dates
    base = apollo()
    base["fields"][("o-1", "spread")] = "0.5"
    base["published"].update({"o-1": 60.0, "o-9": 940.0})
    base["dates"] = {"o-1": "2025-12-31", "o-9": "2025-12-31"}
    got = signature.q8_large_share(make_ctx(tmp_path, base, {"fields": {("o-1", "spread"): "4.5"}}))
    assert got["evidence"]["latest_report_date"] == DATE
    assert got["answer"] is True and got["evidence"]["over"] == ["2025-12-31"]


# --- every question runs; an exception is a yes ---------------------------------------------------------------------------------

def test_a_question_that_raises_answers_yes_and_every_question_still_runs(tmp_path, monkeypatch):
    def boom(*a, **k):
        raise RuntimeError("no page")
    monkeypatch.setattr(facts, "rows_page", boom)
    sig = signature.signature_test(apollo_ctx(tmp_path))
    got = {a["question"].split()[0]: a for a in sig["answers"]}
    assert len(got) == 8 and sig["needs_owner"] is True
    assert got["Q3"]["answer"] is True and "RuntimeError: no page" in got["Q3"]["evidence"]["error"]
    assert all(got[q]["answer"] is False for q in ("Q1", "Q2", "Q4", "Q5", "Q6", "Q7", "Q8"))


def test_signature_names_no_model_and_imports_no_model_client():
    text = (Path(signature.__file__)).read_text(encoding="utf-8")
    for name in ("int_observation", "wh_fact_observation", "int_field_read", "class_value_rule", "int_class_text_rule",
                 "claude_agent_sdk", "anthropic", "openai"):
        assert name not in text, name
    assert text.isascii()
