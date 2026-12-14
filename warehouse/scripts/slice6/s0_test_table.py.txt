"""S0 item 2: per-test table of the dbt tests that warned in the last full build.

Read-only on dbt output. Standard library only. Re-runnable:
    warehouse\\.venv\\Scripts\\python.exe warehouse\\scripts\\slice6\\s0_test_table.py

Reads warehouse/target/run_results.json, manifest.json, dbt_project.yml.
Writes:
  warehouse/scripts/slice6/s0_test_raw.tsv   raw list (name, file, status, failures, warn_if, error_if,
                                             severity, depends-on models, ceiling var and value)
  warehouse/docs/s0_test_table.csv           the per-test table (raw columns plus the hand-written columns)
  warehouse/docs/s0_test_summary_counts.txt  counts used by s0_test_table.md

The columns what_it_counts, group, covered_by and note were written by hand from the test SQL
(tests/*.sql and tests/generic/*.sql). They live in SQL_TESTS below (one entry per SQL-file test) and in
family_entry() (generic tests declared in yml). A test not found in either is written with group
UNCLASSIFIED so it cannot pass unnoticed.
"""
import csv
import json
import os
import re
import sys
from collections import Counter

HERE = os.path.dirname(os.path.abspath(__file__))
WH = os.path.abspath(os.path.join(HERE, "..", ".."))
TARGET = os.path.join(WH, "target")
RAW_OUT = os.path.join(HERE, "s0_test_raw.tsv")
CSV_OUT = os.path.join(WH, "docs", "s0_test_table.csv")
CNT_OUT = os.path.join(WH, "docs", "s0_test_summary_counts.txt")

TREATMENT = {
    "comparison": "pin", "bookkeeping": "pin", "parsing": "pin", "held_slice9": "pin",
    "reader_coverage": "finding", "value_doubt": "finding",
}

# name -> (group, covered_by, rows, what_it_counts, note)
# covered_by is only used for finding rows; "" otherwise.
UR = "unresolved field values by reason"
SQL_TESTS = {
    "baseline_cmp_excluded_quarter": ("comparison", "", "yes",
        "A fund-quarter left out of the comparison because production has no rows for it.", ""),
    "baseline_filed_fair_value_differs_corrected": ("comparison", "", "yes",
        "A production holdings row (stg_holdings) with a fair-value correction whose value differs from the filed fair-value fact on its context.",
        "Reads stg_holdings (production's rows) against the filed fact, not warehouse values. Group is uncertain (could be bookkeeping of corrections)."),
    "baseline_filed_fair_value_no_fact": ("comparison", "", "yes",
        "A production holdings row (stg_holdings) whose context has no fair-value fact in the filing.",
        "DIFFERS FROM SPEC (spec lists it as a finding). Reads stg_holdings = production's rows, so it measures production's rows against the filing, not a warehouse value; the warehouse equivalent would be a published position with no read fair value. Uncertain: owner may prefer finding."),
    "baseline_filed_position_fact_no_row": ("reader_coverage", "new_model_needed", "yes",
        "A fact on an investment-identifier context that sits in no kept table row and is not hidden.", ""),
    "baseline_filing_single_form_type": ("bookkeeping", "", "yes",
        "A production accession whose holdings rows carry more than one form type or report date.",
        "Reads stg_holdings only (loader check on production's rows)."),
    "baseline_fund_quarter_without_positions": ("reader_coverage", "new_model_needed", "yes",
        "A fund-quarter that has filed financials (fact_fund_period) but no positions.", ""),
    "baseline_int_aggregate_fair_value_two_precisions": ("value_doubt", "new_model_needed", "yes",
        "An aggregate row whose fair-value facts carry two numbers at different precision (finer taken, other kept).",
        "One fund; ruling R4 says the finer is taken, so these are known-explained; still a read value with a second candidate."),
    "baseline_int_aggregate_level_unknown": ("reader_coverage", "new_model_needed", "yes",
        "An aggregate row whose level (fund total, subtotal) the label does not state.", "All 47 are one fund's cash bucket per header."),
    "baseline_int_block_layout_not_described": ("reader_coverage", "already a ledger finding (blocks, 83) ; test is a rise guard", "no",
        "A fund whose count of layout_not_described block findings is above its ceiling (one row per fund).",
        "WARN-ONLY: severity warn, not a ceiling-above-zero error test. Failures today are a rise above the per-fund ceiling, not the whole count. Aggregate per fund only."),
    "baseline_int_block_no_membership": ("reader_coverage", "already a ledger finding (blocks, 83) ; test is a rise guard", "no",
        "A fund whose count of blocks with no membership is above its ceiling (one row per fund).",
        "WARN-ONLY: severity warn. Failures today are a rise above the per-fund ceiling. Aggregate per fund only."),
    "baseline_int_correction_identifier_production_context": ("comparison", "", "yes",
        "An identifier-keyed correction whose production holdings rows name a context other than the one matched here.",
        "Reads stg_holdings (production) against warehouse target matching."),
    "baseline_int_correction_identifier_several": ("bookkeeping", "", "yes",
        "An identifier-keyed correction whose text matches several positions of the filing.", ""),
    "baseline_int_field_corrected_sum_not_tied": ("value_doubt", "new_model_needed", "yes",
        "A fund-quarter whose corrected published fair value does not tie to the filed total investments (or has non-normalised fair values).",
        "Same macro as the normalised-basis test; a set-pin test also exists. Row = fund and report date. Filed total is warehouse-side fact_fund_period source."),
    "baseline_int_field_normalised_maturity_before_report_date": ("value_doubt", "new_model_needed", "yes",
        "A normalised maturity date earlier than the position's report date.",
        "Spec 2.4 lists 'maturity page vs tag'; this test is a different check (date before report date)."),
    "baseline_int_field_normalised_sum_not_tied": ("value_doubt", "new_model_needed", "yes",
        "A fund-quarter whose normalised published fair value does not tie to the filed total investments.",
        "Row = fund and report date."),
    "baseline_int_field_read_cost_filer_concept": ("value_doubt", "new_model_needed", "yes",
        "A position whose cost is read under a fund rule (concept_is_cost) and differs from the standard-concept cost.",
        "UNCERTAIN group: the header calls it measured-not-built and informational; could be bookkeeping (pin)."),
    "baseline_int_field_read_unresolved_cost": ("reader_coverage", UR, "yes",
        "A position whose cost could not be decided at the read stage (int_field_read), value left empty.",
        "Read stage, earlier than int_field_normalised; the 2.4 source is the normalised stage, so overlap needs checking."),
    "baseline_int_field_read_unresolved_interest_rate_tag": ("reader_coverage", UR, "yes",
        "A position whose interest_rate_tag could not be decided at the read stage.", "Read stage; see note on cost."),
    "baseline_int_field_read_unresolved_principal_amount": ("reader_coverage", UR, "yes",
        "A position whose principal_amount could not be decided at the read stage.", "Read stage; see note on cost."),
    "baseline_int_field_read_unresolved_spread": ("reader_coverage", UR, "yes",
        "A position whose spread could not be decided at the read stage.", "Read stage; see note on cost."),
    "baseline_int_filing_new_only": ("comparison", "", "yes",
        "A fund and report date where filing selection chose a filing and production has no holdings rows.", "Filing-set comparison."),
    "baseline_int_filing_refused": ("reader_coverage", "new_model_needed", "yes",
        "A fund and report date where filing selection refused to choose a filing.",
        "UNCERTAIN: spec groups 'filing set' tests under comparison, but this reads only int_filing_selected (no production side)."),
    "baseline_int_label_head_cut_over_cut": ("value_doubt", "new_model_needed", "yes",
        "A published position whose issuer name was cut at a brand heading although the brand begins the legal name.", "Known wrong issuers."),
    "baseline_int_label_row_number_page_held": ("parsing", "", "yes",
        "A context whose trailing number is not taken as a row number because the page prints it at the end of a name cell.",
        "UNCERTAIN: could be value_doubt; the label itself is kept whole."),
    "baseline_int_label_unparsed": ("reader_coverage", "new_model_needed", "yes",
        "A published label a fund rule covers by date but could not be read (outcome unparsed), with a reason suffix.",
        "Related per-fund ceiling test int_label_unparsed_fund_ceiling passes (ceiling 0 per key)."),
    "baseline_int_page_cell_row_width": ("parsing", "", "yes",
        "A schedule-table row whose cell width differs from the table's modal width.", "One fund's header and total rows."),
    "baseline_int_page_field_fact_no_column": ("parsing", "", "yes",
        "A placed fact read as a field whose cell gets no column (row width differs or left of the first leaf).",
        "Per header all on total rows of one fund; UNCERTAIN vs reader_coverage."),
    "baseline_int_page_field_split_columns": ("parsing", "", "yes",
        "A schedule table and field whose facts fall under two or more header signatures.", "Row = table and field."),
    "baseline_int_page_heading_close_unmatched": ("parsing", "", "yes",
        "A printed total row that closes no heading (close_unmatched).", "8,779 rows; most are structure, not errors."),
    "baseline_int_page_heading_with_facts": ("parsing", "", "yes",
        "A heading row that carries facts.", ""),
    "baseline_int_page_name_cell_cut_refused": ("parsing", "", "yes",
        "A published position whose issuer cell cut the rule refused (instrument cut refused).",
        "UNCERTAIN: row is a published position (could be reader_coverage)."),
    "baseline_int_page_position_no_column": ("reader_coverage", "new_model_needed", "yes",
        "A published position whose printed row has no cell under any header column.", "The position of the one headerless table."),
    "baseline_int_page_table_no_header": ("parsing", "", "yes",
        "A positions table with no header taken (header_status none or ambiguous).", ""),
    "baseline_int_page_total_row_context_not_aggregate": ("parsing", "", "yes",
        "A printed total row whose context is not an aggregate.",
        "UNCERTAIN vs reader_coverage; the ledger already carries 10 total-row findings (may cover)."),
    "baseline_int_page_total_row_context_unresolved": ("parsing", "", "yes",
        "A printed total row whose context could not be resolved.", "Same uncertainty as context_not_aggregate."),
    "baseline_int_page_total_row_entity_schedule_total": ("parsing", "", "yes",
        "A printed total row that is an entity's own schedule total.", "1,641 rows; expected structure."),
    "baseline_int_page_total_row_not_period_end": ("parsing", "", "yes",
        "A printed total row whose context is not the period end.", "Same uncertainty as context_not_aggregate."),
    "baseline_int_position_heading_sibling_sections": ("parsing", "", "yes",
        "A published position whose level-1 and level-2 headings both name controlled or affiliated with different text.", ""),
    "baseline_int_rate_adjacent_pairs": ("bookkeeping", "", "yes",
        "A pair where a position takes the rate facts of its neighbouring rate-only context (fund wrapper rule).", ""),
    "baseline_int_repeated_commitment_value": ("value_doubt", "new_model_needed", "yes",
        "A commitment line whose fair value is printed again on a line of the same borrower in the same schedule.",
        "All 24 on one fund's JV schedule, unpublished; spec lists as finding."),
    "baseline_int_source_row_unresolved": ("reader_coverage", "unresolved rows", "yes",
        "A context whose role could not be decided; left out of the published set.", ""),
    "baseline_int_text_all_in_tag_is_leg": ("value_doubt", "cash plus PIK not equal to all-in (partial)", "yes",
        "A row where the all-in tag equals the spread or floor alone with no agreeing printed rate.", "One filer's tags."),
    "baseline_int_text_code_no_rule_no_legend": ("reader_coverage", "new_model_needed", "yes",
        "A (fund, rate code) pair printed in a rate column that no rule maps and no filer legend defines.", "Row = fund and code, not a position."),
    "baseline_int_text_leg_identity_fail": ("value_doubt", "cash plus PIK not equal to all-in", "yes",
        "A row failing a leg identity (cash plus PIK, PIK or cash above all-in, floor and spread).", ""),
    "baseline_int_text_legend_rule_disagrees": ("bookkeeping", "", "yes",
        "A map_code rule that the filer's own legend contradicts or defines two ways.",
        "UNCERTAIN: counts rules, not data rows; could be value_doubt."),
    "baseline_int_text_proposal_contradicted": ("bookkeeping", "", "yes",
        "An agent proposal (code or number role) that some check contradicts.",
        "UNCERTAIN: counts proposals, not published values."),
    "baseline_int_text_proposal_contradicted_small": ("bookkeeping", "", "yes",
        "An agent proposal that a check fails on at least 2 rows and half of its compared rows.", "UNCERTAIN, as above."),
    "baseline_int_text_rate_constraint_dropped": ("value_doubt", "new_model_needed", "yes",
        "A rate reading not applied because it breaks a constraint (spread or floor with no reference rate, fixed beside floating).", ""),
    "baseline_int_text_rate_constraint_fail": ("value_doubt", "partial: cash plus PIK not equal to all-in (c4); base-rate level (c5) new_model_needed", "yes",
        "A position whose rule-read fields fail the leg identity (c4) or the base-rate level (c5).", "Spec lists as finding."),
    "baseline_int_text_rate_unread": ("reader_coverage", "new_model_needed", "no",
        "A group (fund, column unit, shape, status) of printed rate cells the accepted rules leave unread.",
        "Aggregate: a row is a group with cell and position counts; the group rows are listable but the cells are not."),
    "baseline_int_text_reference_rate_code_not_mapped": ("reader_coverage", "new_model_needed", "yes",
        "A published position whose reference-rate cell starts with a code no fund rule maps.",
        "43,437 rows, nearly all common codes (SOFR, S, L) the wrappers never list; as a finding this would be the largest group by far."),
    "baseline_int_text_reference_rate_column_not_found": ("reader_coverage", "new_model_needed", "yes",
        "A published position whose table has no column that an existing read_printed_column rule names.", "2,271 of 2,272 are one fund's unfunded-commitment table."),
    "baseline_label_split_no_fit": ("reader_coverage", "new_model_needed", "yes",
        "A published label whose date a label_split rule covers but whose core text no covering rule fits.", ""),
    "baseline_one_asset_category_per_position": ("held_slice9", "", "yes",
        "A production position_id with more than one asset category across observations (fact_observation).", "Held for slice 9."),
    "baseline_one_borrower_per_position": ("held_slice9", "", "yes",
        "A production position_id with more than one borrower entity across observations.", "Held for slice 9."),
    "baseline_one_instrument_type_per_position": ("held_slice9", "", "yes",
        "A production position_id with more than one instrument type across observations.", "Held for slice 9."),
    "baseline_one_lien_per_position": ("held_slice9", "", "yes",
        "A production position_id with more than one lien across observations.", "Held for slice 9."),
    "baseline_one_sector_per_borrower": ("held_slice9", "", "yes",
        "A borrower entity with more than one GICS sector at the baseline date (fact_observation).", "Held for slice 9."),
}


def family_entry(name, meta):
    """Generic tests declared in yml. meta = test_metadata dict (name, kwargs). Returns (group, covered, rows, what, note, ceil_var, ceil_key)."""
    g = meta.get("name", "")
    kw = meta.get("kwargs", {})
    if g == "baseline_cmp_amount_cause":
        d = kw.get("detail")
        what = "An amount pair (field %s, %s basis) of cmp_amount where the new value differs from production's, cause '%s'%s." % (
            kw["field"], kw["basis"], kw["cause"], (" detail '%s'" % d) if d else "")
        note = ""
        if kw["cause"] in ("owner_review", "not_yet_explained"):
            note = "Cause not yet explained or owner ruling pending; the pin freezes an open item."
        return ("comparison", "", "yes", what, note, "cmp_amount_detail_max" if d else "cmp_amount_max",
                "%s.%s.%s" % (kw["basis"], kw["field"], (kw["cause"] + "|" + d) if d else kw["cause"]))
    if g == "baseline_cmp_rate_cause":
        d = kw.get("detail")
        what = "A rate pair (field %s, %s basis) of cmp_rate where the new value differs from production's, cause '%s'%s." % (
            kw["field"], kw["basis"], kw["cause"], (" detail '%s'" % d) if d else "")
        note = ""
        if kw["cause"] in ("owner_review", "not_yet_explained"):
            note = "Cause not yet explained or owner ruling pending; the pin freezes an open item."
        if "nsnl" in (d or ""):
            note = (note + " " if note else "") + "Detail 'nsnl_*_not_read' is the warehouse not reading what production has (a reader gap seen from the comparison)."
        return ("comparison", "", "yes", what, note, "cmp_rate_detail_max" if d else "cmp_rate_max",
                "%s.%s.%s" % (kw["basis"], kw["field"], (kw["cause"] + "|" + d) if d else kw["cause"]))
    if g == "baseline_cmp_cause":
        what = "A one-sided row of cmp_row_set (present on one side only), %s basis, cause '%s'." % (kw["basis"], kw["cause"])
        note = "Cause not yet explained; the pin freezes an open item." if kw["cause"] in ("not_yet_explained", "owner_review") else ""
        return ("comparison", "", "yes", what, note, "baseline_max", "cmp_%s_%s" % (kw["basis"], kw["cause"]))
    if g == "baseline_correction_count":
        key = kw["key"]
        what = "A correction-model row with key '%s' (outcome|reason, row_reason or key_resolution)." % key
        note = ""
        if key.split("|")[0] in ("deferred", "failed", "rejected"):
            note = "Deferred, failed and rejected corrections become findings through spec 2.4 (corrections not applied), not through this test."
        if key == "production_bridge":
            note = "Target resolved through production's context bridge; UNCERTAIN vs comparison."
        return ("bookkeeping", "", "yes", what, note, kw["ceiling_var"], key)
    if g == "baseline_corrected_amount_changed":
        what = "A published %s row whose corrected value, status or date differs from the normalised value (a correction moved it)." % kw["field"]
        return ("bookkeeping", "", "yes", what, "", kw.get("ceiling_var", "corrected_amount_changed_max"), kw["field"])
    if g == "baseline_normalised_unresolved":
        what = "A position whose %s was left unresolved at the normalised stage, reason '%s'." % (kw["field"], kw["reason"])
        note = ""
        if kw["reason"] == "text_not_read":
            note = "The coarse reason that spec 2.3 splits into six."
        if kw["reason"] in ("values_differ", "pik_above_rate"):
            note = "Spec 2.3: disposable only with a page citation."
        if kw["field"] == "interest_rate_cash" or kw["field"] == "interest_rate":
            note = (note + " " if note else "") + "equal counts in the interest_rate and interest_rate_cash tests; probably the same rows counted twice (not verified)."
        return ("reader_coverage", UR, "yes", what, note, "baseline_max",
                "int_field_normalised_unresolved_%s_%s" % (kw["field"], kw["reason"]))
    return None


def parse_number(s):
    if s is None:
        return ""
    m = re.search(r"-?\d+", str(s))
    return m.group(0) if m else ""


def main():
    with open(os.path.join(TARGET, "run_results.json"), encoding="utf-8") as fh:
        rr = json.load(fh)
    with open(os.path.join(TARGET, "manifest.json"), encoding="utf-8") as fh:
        mf = json.load(fh)
    nodes = mf["nodes"]
    status_counts = Counter()
    zero_pass = Counter()
    rows = []
    for r in rr["results"]:
        uid = r["unique_id"]
        if not uid.startswith("test."):
            continue
        st = r["status"]
        status_counts[st] += 1
        n = nodes.get(uid)
        if n is None:
            continue
        cfg = n.get("config", {})
        if st == "pass":
            ei = cfg.get("error_if")
            zero_pass["error_if=%s severity=%s" % (ei, cfg.get("severity"))] += 1
        if st != "warn":
            continue
        deps = [d.split(".")[-1] for d in n.get("depends_on", {}).get("nodes", []) if d.startswith("model.") or d.startswith("seed.") or d.startswith("source.")]
        rows.append((n, r, cfg, deps))
    rows.sort(key=lambda x: x[0]["name"])

    raw_cols = ["test_name", "file", "status", "failures", "warn_if", "error_if", "severity", "depends_on", "ceiling_var", "ceiling_value"]
    out_rows = []
    for n, r, cfg, deps in rows:
        name = n["name"]
        meta = n.get("test_metadata") or {}
        fam = family_entry(name, meta) if meta.get("name", "").startswith("baseline_") else None
        ceil_var = ""
        ceil_val = parse_number(cfg.get("error_if"))
        if fam:
            group, cov, rowsflag, what, note, cv, ck = fam
            ceil_var = "%s[%s]" % (cv, ck)
        elif name in SQL_TESTS:
            group, cov, rowsflag, what, note = SQL_TESTS[name]
            raw = n.get("raw_code", "") or ""
            m = re.search(r"var\('([A-Za-z0-9_]+)'\)\['([^']+)'\]", raw)
            if m:
                ceil_var = "%s[%s]" % (m.group(1), m.group(2))
            else:
                vs = sorted(set(re.findall(r"var\(\s*'([A-Za-z0-9_]+)'", raw)))
                ceil_var = ",".join(vs)
        else:
            group, cov, rowsflag, what, note = "UNCLASSIFIED", "", "?", "", "no entry in SQL_TESTS or family_entry"
        if cfg.get("severity") == "warn":
            ceil_val = "per-fund ceiling (warn only)"
        treat = TREATMENT.get(group, "UNCLASSIFIED")
        if treat != "finding":
            cov = ""
        elif not cov:
            cov = "new_model_needed"
        out_rows.append({
            "test_name": name,
            "file": n.get("original_file_path", "").replace("\\", "/"),
            "failures_today": r.get("failures"),
            "ceiling_var": ceil_var,
            "ceiling_value": ceil_val,
            "reads_models": ";".join(deps),
            "what_it_counts": what,
            "group": group,
            "proposed_treatment": treat,
            "covered_by": cov,
            "note": ("rows=%s. %s" % (rowsflag, note)).strip(),
            # raw extras
            "_status": r["status"], "_warn_if": cfg.get("warn_if"), "_error_if": cfg.get("error_if"), "_severity": cfg.get("severity"),
        })

    with open(RAW_OUT, "w", encoding="utf-8", newline="") as fh:
        fh.write("\t".join(raw_cols) + "\n")
        for o in out_rows:
            fh.write("\t".join(str(x) for x in [o["test_name"], o["file"], o["_status"], o["failures_today"], o["_warn_if"],
                                                o["_error_if"], o["_severity"], o["reads_models"], o["ceiling_var"], o["ceiling_value"]]) + "\n")
    cols = ["test_name", "file", "failures_today", "ceiling_var", "ceiling_value", "reads_models", "what_it_counts",
            "group", "proposed_treatment", "covered_by", "note"]
    os.makedirs(os.path.dirname(CSV_OUT), exist_ok=True)
    with open(CSV_OUT, "w", encoding="utf-8", newline="") as fh:
        w = csv.DictWriter(fh, fieldnames=cols, extrasaction="ignore")
        w.writeheader()
        for o in out_rows:
            w.writerow(o)

    gcount = Counter(o["group"] for o in out_rows)
    tcount = Counter(o["proposed_treatment"] for o in out_rows)
    warn_only = [o["test_name"] for o in out_rows if o["_severity"] == "warn"]
    lines = []
    lines.append("build generated_at: %s" % rr["metadata"]["generated_at"])
    lines.append("test status counts: %s" % dict(status_counts))
    lines.append("warn tests: %d" % len(out_rows))
    lines.append("warn-only (severity warn): %s" % warn_only)
    lines.append("by group: %s" % dict(gcount))
    lines.append("by treatment: %s" % dict(tcount))
    lines.append("failures total: %d" % sum(int(o["failures_today"] or 0) for o in out_rows))
    gf = Counter()
    for o in out_rows:
        gf[o["group"]] += int(o["failures_today"] or 0)
    lines.append("failures by group: %s" % dict(gf))
    lines.append("pass tests by (error_if, severity):")
    for k, v in sorted(zero_pass.items(), key=lambda kv: -kv[1]):
        lines.append("  %5d  %s" % (v, k))
    txt = "\n".join(lines)
    with open(CNT_OUT, "w", encoding="utf-8") as fh:
        fh.write(txt + "\n")
    print(txt)
    print("wrote", RAW_OUT)
    print("wrote", CSV_OUT)
    return 0


if __name__ == "__main__":
    sys.exit(main())
