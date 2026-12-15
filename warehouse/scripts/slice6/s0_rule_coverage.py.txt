"""S0 item 5: rule coverage map, production ledger against warehouse checks.

Reads one production batch ledger (findings_ledger.csv) read-only, counts findings per rule and
per v0.5 fund (any quarter, any state), and writes warehouse/docs/s0_rule_coverage_map.csv.
The mapping columns (what the rule flags, the warehouse check, the grade) are written by hand in
MAPPING below after reading both code bases; this script only joins them to the counts.

Usage (from the worktree root):
    warehouse\\.venv\\Scripts\\python.exe warehouse\\scripts\\slice6\\s0_rule_coverage.py ^
        --ledger "<main checkout>\\data\\output\\batches\\b1116a\\findings_ledger.csv" --batch b1116a

Standard library only. Writes only under warehouse/docs/.
"""
from __future__ import annotations

import argparse
import csv
import os
import sys
from collections import Counter, defaultdict
from datetime import datetime
from pathlib import Path

FUNDS = [
    ("0001803498", "bcred"),
    ("0001812554", "blue_owl"),
    ("0001287750", "ares"),
    ("0001838126", "hps"),
    ("0001837532", "apollo"),
]

COLUMNS = ["rule_id", "what_it_flags", "prod_definition", "findings_total", "findings_bcred",
           "findings_blue_owl", "findings_ares", "findings_hps", "findings_apollo", "status_mix",
           "fair_value_total", "warehouse_check", "warehouse_definition", "grade", "difference", "note"]

# rule_id -> dict(what_it_flags, prod_definition, warehouse_check, warehouse_definition, grade,
#                 difference, note). Filled by hand on 2026-12-14 after reading both code bases;
# see warehouse/docs/s0_rule_coverage_map.md. Production paths are relative to the main checkout,
# warehouse paths to the worktree. CV = pipeline/column_validation.py, OC = pipeline/oracle_checks.py.
def _m(what, prod, wh, whdef, grade, diff, note=""):
    return {"what_it_flags": what, "prod_definition": prod, "warehouse_check": wh,
            "warehouse_definition": whdef, "grade": grade, "difference": diff, "note": note}


_SUM = ("int_field_corrected_sum_not_tied (macros/sum_not_tied_rows.sql:18-24; "
        "tests/baseline_int_field_corrected_sum_not_tied.sql:7)")
_SUM_DEF = ("per fund and report date, the warehouse's published fair value after corrections against the filed "
            "investments total (stg_fund_financials), with or without cash rows by the A04 evidence rule or the "
            "wrapper declaration; not tied when the difference is above 500,000 USD (dbt_project.yml:22), or no "
            "filed total, or a fair value not normalised")
_PCT = ("planned slice 6: sum of pct of net assets out of range (spec 2.4; plan S0 item 4, S6)")
_ROLE = ("planned slice 6: rows with no decided role (spec 2.4; today tests/baseline_int_source_row_unresolved.sql:4-6)")
_ROLE_DEF = "contexts whose role (position, aggregate, ...) could not be decided; left out of the published set"
_K1 = ("int_text_class_constraint_finding K1 (seeds/class_constraint.csv:2; macros/class_constraint.sql:66); "
       "N6 (models/intermediate/checks/int_text_name_constraint.sql:26)")
_K1_DEF = ("K1: a debt-family position with none of principal, rate, spread on the row fails. N6: an instrument text "
           "with a debt word has a principal, a rate or a spread on the row")
_FUND_FIN = "Warehouse has no check on fund financials; it reads production's financials file (stg_fund_financials) only for the sum check."
_SPREAD_BOUND = "baseline_int_field_normalised_rate_bound_spread (tests/baseline_int_field_normalised_rate_bound_spread.sql:6); planned slice 6 rate outside 0 to 40"
_SPREAD_BOUND_DEF = "a normalised spread below 0 or above 40; ceiling 0 today"
_DUP_DIFF = ("Warehouse grain is (accession, context_id); no test found for one printed line carried by two contexts. "
             "Indirect only: such a duplicate inside a printed block makes the block not tie (int_block_finding); "
             "int_repeated_commitment_value covers commitment lines only.")

MAPPING: dict[str, dict[str, str]] = {
    "nonaccrual_flag": _m(
        "Not a defect test: a presence signal per fund-quarter counting positions in nonaccrual_flags.csv (weak tier, status warn).",
        "scripts/shadow_adapter.py:371-392",
        "int_position_status_check (tests/int_position_status_check_not_tied_ceiling.sql:22); cmp_nonaccrual (tests/cmp_nonaccrual_not_explained_ceiling.sql)",
        "footnote statuses per filing that do not tie to the share the fund states, per fund and measure; ceiling test",
        "by_name",
        "Production only counts flagged positions; nothing fails. The warehouse publishes the status and tests it against the fund's stated share: a different and stronger test."),
    "X02": _m(
        "A PRIVATE_CREDIT row (not asset_category FUND, not PRIVATE_CREDIT_FUND) with no interest_rate and no basis_spread.",
        "CV:716-730", _K1, _K1_DEF, "by_name",
        "K1 and N6 pass a loan that has a principal but no rate and no spread; X02 flags it. Warehouse rates absent with reason no_fact (26,975 published interest_rate values in int_field_corrected, read 2026-12-14) are outside the planned 'unresolved by reason' findings, which cover unresolved values only (text_not_read 1,895)."),
    "F28": _m(
        "Fund-quarter where fund financials exist and holdings do not, or the reverse.",
        "pipeline/validate_fund_financials.py:787-792",
        "baseline_fund_quarter_without_positions (tests/baseline_fund_quarter_without_positions.sql:4-6); sum check rows with filed_total null (macros/sum_not_tied_rows.sql:21)",
        "a financials row with no positions (on production's holdings, via fact_fund_period); a fund-quarter with warehouse positions and no filed total is listed by the sum check",
        "by_name",
        "Each test covers one direction. The first reads production's holdings (fact_observation), not the warehouse's own rows. Both are ceiling tests, not ledger findings."),
    "C107": _m(
        "cost < 0 (no exemption).", "CV:400-406",
        "planned slice 6: negative cost or fair value (spec 2.4, sanity bounds from production)", "not built", "planned_slice6",
        "Close. C107 was deliberately not scope-cut (CV:394-399). The plan's must-not-flag case (an HPS unfunded line with a small negative cost) makes the planned check narrower than C107."),
    "X06": _m(
        "fair_value > 0 and principal_amount_usd > 10 x fair_value, not an unfunded line.", "CV:414-427",
        "none", "", "none",
        "Planned 'fair value over 10 times cost' compares fair value with cost, not principal with fair value."),
    "FX01": _m(
        "DIRECT_LENDING row with a non-USD principal currency, a numeric principal and no principal_amount_usd.", "CV:428-437",
        "principal_amount_usd unresolved, reason no_fx_rate (macros/amount_normalised.sql:158,167); generic test baseline_normalised_unresolved pair principal_amount_usd|no_fx_rate (tests/generic/baseline_normalised_unresolved.sql; dbt_project.yml:995,1407)",
        "a principal_amount_usd whose rule is to_usd and has no FX rate is unresolved with reason no_fx_rate; counted against a ceiling (1 today)",
        "same_test",
        "Production: direct lending only; warehouse: all positions. Warehouse also has principal_unresolved (macros/amount_normalised.sql:164). Ceiling test today; becomes a finding through spec 2.4 'unresolved field values'. Not checked: that every non-USD principal gets the to_usd rule."),
    "PP03": _m(
        "Row whose source period is before report_date (comparative-period fact). Track only.",
        "CV:1231-1235; pipeline/position_purity.py:323-338",
        "none", "", "none",
        "Structural in the warehouse: a position context must have its fair value dated at the filing's period end (tests/int_source_row_position_has_fair_value.sql:2-5, error), so a comparative context is never a position."),
    "A07": _m(
        "Fund-quarter (published basis) whose sum of pct_of_net_assets is outside 50 to 250; warn when a row is above 25.",
        "OC:538-580", _PCT, "not built", "planned_slice6",
        "Range not fixed in the plan. Production holds three ranges for the same sum: A07 50-250, PCT01 above 225 (PCT02 below 50), F22 50-400."),
    "text_pathway": _m(
        "Informational re-verify reason: the published value came from identifier text, so it cannot be checked against a tagged fact.",
        "pipeline/provenance_reverify.py:246,761", "none", "", "none",
        "A provenance label, not a defect test. The warehouse names the rule (and grade) behind every value (spec 2.1, 2.8)."),
    "SRC_BDC01": _m(
        "Blocking current-period source row (XBRL context) missing from pipeline output, unless the source-only review documents it as a non-position.",
        "CV:1301-1349 (rule map :1318)", _ROLE + "; int_block_finding", _ROLE_DEF, "planned_slice6",
        "Partial. Warehouse rows are built from the filed contexts, so a position goes missing only if its role is undecided (planned finding) or decided wrongly as non-position. A wrong non-position role shows only as a block that does not tie, and not at all outside blocks."),
    "C103": _m(
        "fair_value < 0 with cost not negative and no unfunded-commitment marker.", "CV:357-367",
        "planned slice 6: negative cost or fair value", "not built", "planned_slice6",
        "Close: production already exempts sign-consistent unfunded lines, as the plan's must-not-flag case intends."),
    "pct_of_net_assets_identity": _m(
        "Published row where fair_value differs from pct_of_net_assets/100 x fund net assets by more than 10 pct of fair value and more than 0.06 percentage points.",
        "scripts/shadow_identity_engine.py:341-352", "none", "", "none",
        "The planned pct check is the fund-quarter sum, not the row identity."),
    "X01": _m(
        "PRIVATE_EQUITY row, not PREFERRED_EQUITY, with interest_rate > 0.", "CV:703-715",
        "int_text_class_constraint K11 and K2 (seeds/class_constraint.csv:3,12; macros/class_constraint.sql:67,84)",
        "K11: equity other than preferred and warrants with a rate or spread, information only. K2: equity other than preferred with a spread or reference rate fails",
        "by_name",
        "K11 never fails, so it never becomes a finding. K2 fails on a spread or reference rate, not on a rate. Warrants: X01 flags them, K11 excludes them."),
    "issuer_name_printed": _m(
        "Published issuer is not the company printed in the row's name cells (page test); fallback shape test flags names equal to an industry label or starting with a section word.",
        "pipeline/candidate_rules.py:261-300 (wired scripts/shadow_identity_engine.py:228,448)",
        "int_text_name_finding N4; N3 and N10 (models/intermediate/checks/int_text_name_constraint.sql:17,23,50)",
        "N3 (hard, build-blocking): a page issuer comes from the own row or a row with facts above. N4: page issuer and label issuer agree. N10: issuer has a letter, no bracketed footnote number, no affiliation word",
        "by_name",
        "The warehouse publishes the page cell, so 'published differs from printed' can only arise from a wrong cell (N3). N4 compares page with label, a different pair. No warehouse counterpart found for the shape test."),
    "B02": _m(
        "Two rows of one fund-quarter repeat a position key with the same schedule, maturity, rates, spread, principal, shares and fair value (twin-line exemptions).",
        "OC:665-742", "none", "", "none", _DUP_DIFF),
    "agentA_maturity_vs_xbrl": _m(
        "Maturity parsed from the identifier (member label) differs from the tagged maturity; kept unless the printed line confirms the published value.",
        "scripts/shadow_agent_a_engine.py:242-247 (repair :18-30)",
        "planned slice 6: maturity page against tag (spec 2.11 item 1; plan S1)", "not built", "planned_slice6",
        "Close for Apollo; all 8 findings are Apollo. Spec 2.11 item 1 compares Apollo's label text with the tag; plan S1 also compares the printed page column with the tag. Production compares the label with the tag, then the printed line."),
    "blocking_source_position_like_parser_mismatch": _m(
        "Source-only row with no output identity whose text shows company, instrument, legal suffix, rate or maturity signals.",
        "pipeline/source_reconciliation.py:1103 (description :329)", _ROLE + "; int_block_finding", _ROLE_DEF, "planned_slice6",
        "As SRC_BDC01: covered only when the role is undecided or a block fails to tie."),
    "fv_conservation": _m(
        "Fund-quarter where summed published fair value misses its anchor (verified override, companyfacts FV plus cash, companyfacts FV, schedule total) by more than 0.5 pct.",
        "scripts/shadow_conservation_engine.py:89-110 (band :83)", _SUM + "; int_block_finding (fund-total block)", _SUM_DEF, "same_test",
        "Tolerance: warehouse 500,000 USD absolute, production 0.5 pct relative. Anchor: warehouse companyfacts investments only, no verified override, no schedule-total fallback (a missing filed total is listed instead). Ceiling test pinned by key today, not a ledger finding; the fund-total block ties to the printed total at 0 units."),
    "X07": _m(
        "fair_value > 10 x cost, both positive, asset_class not PRIVATE_EQUITY.", "CV:755-768",
        "planned slice 6: fair value over 10 times cost", "not built", "planned_slice6",
        "Close. Production excludes equity; the plan does not say whether the warehouse check will."),
    "X11": _m(
        "BDC loan with fair_value > 0 and no principal_amount, not an underlying-schedule row.", "CV:790-799",
        "int_text_class_constraint K12 (seeds/class_constraint.csv:13)", "debt with no tagged principal; information only, never fails",
        "by_name",
        "K12 is never a finding. Warehouse principals absent with reason no_fact (11,859 published values) are outside the planned unresolved findings."),
    "C115": _m("basis_spread > 15 or < 0.", "CV:504-510", _SPREAD_BOUND, _SPREAD_BOUND_DEF, "by_name",
               "Same test, different bound: warehouse 40, production 15, so spreads between 15 and 40 are not flagged."),
    "FX02": _m(
        "BDC row whose fair_value XBRL unit is not USD.", "CV:438-443", "none", "", "none",
        "The warehouse decides a foreign-unit amount through a field rule (unit_foreign selector, macros/field_rule.sql:342; action reported_in_usd). No test found that flags a foreign-unit fair value; not verified what happens to one with no rule."),
    "FX03": _m(
        "BDC row whose cost XBRL unit is not USD.", "CV:445-450", "none", "", "none",
        "As FX02, for cost."),
    "maturity_not_past": _m(
        "DIRECT_LENDING row with a parseable maturity (not 9999-12-31) before report_date.",
        "scripts/shadow_weak_engine.py:157-162",
        "baseline_int_field_normalised_maturity_before_report_date (tests/baseline_int_field_normalised_maturity_before_report_date.sql:5-6)",
        "a normalised maturity date before the position's report date; ceiling 6 (dbt_project.yml:1044)",
        "same_test",
        "Warehouse: all positions, not direct lending only. Warehouse has maturities for Apollo only until plan S1 (spec 2.11); all 6 production findings are Apollo, and the warehouse ceiling is 6 (one loan, six quarters). Ceiling test today; spec 2.5 makes it a finding."),
    "C04": _m(
        "Fund-quarter where fewer than 70 pct of equity rows have shares_held.", "OC:849-878", "none", "", "none",
        "K4 and K5 test principal on equity and shares on debt, not missing shares on equity."),
    "merged_context_excluded": _m(
        "Re-verify reason: the published field was filled from, or conflicts with, another context, so it is not checked against its own fact.",
        "pipeline/provenance_reverify.py:247-248,762-763",
        "baseline_int_rate_adjacent_pairs (tests/baseline_int_rate_adjacent_pairs.sql:7)",
        "pairs where a position takes the rate facts of a neighbouring rate-only context; ceiling 7, one fund",
        "by_name",
        "The warehouse takes another context's value only through int_rate_adjacent (rates, one fund), each pair listed. Production's fills cover other fields too. Informational in production."),
    "PCT01": _m(
        "Fund-quarter (published, BDC, at least 5 non-zero rows) whose sum of pct_of_net_assets is above 225.",
        "pipeline/validate_holdings.py:1576-1595; CV:1098", _PCT, "not built", "planned_slice6",
        "Range not fixed in the plan; see A07 for the three production ranges."),
    "dl_rate_fill": _m(
        "Fund-quarter with at least 10 funded DIRECT_LENDING rows where fewer than 80 pct carry interest_rate or basis_spread.",
        "scripts/shadow_weak_engine.py:165-168", _K1, _K1_DEF, "by_name",
        "Production is a fund-level share; K1 and N6 are row-level and pass a loan with a principal and no rate. See X02."),
    "C01": _m(
        "Fund-quarter where fewer than 80 pct of funded debt rows have a non-zero interest_rate or basis_spread.",
        "OC:808-846", _K1, _K1_DEF, "by_name", "As dl_rate_fill."),
    "SRC_BDC02": _m(
        "Blocking pipeline row with no matching current-period source fact.", "CV:1301-1349 (rule map :1319)",
        "int_source_row_position_has_fair_value (tests/int_source_row_position_has_fair_value.sql:2-5); readings_add_row_has_fair_value",
        "invariant (error): a position context has one fair value dated at its filing's period end; a row a correction adds carries a fair value",
        "by_name",
        "Structural in the warehouse: rows are filed contexts. Rows added by corrections have no filed fact by design and are not flagged. Not a ledger finding."),
    "cost_conservation": _m(
        "Fund-quarter where summed cost misses investments_at_cost (or companyfacts cost, or schedule total) by more than 5 pct.",
        "scripts/shadow_conservation_engine.py:111-131", "none", "", "none",
        "No warehouse sum check on cost; no cost total found in the warehouse models (search for investments_at_cost: no match)."),
    "fmt_basis_spread": _m("basis_spread present and outside 0 to 15.", "scripts/shadow_weak_engine.py:86,116-122",
                           _SPREAD_BOUND, _SPREAD_BOUND_DEF, "by_name", "As C115 (bound 40 against 15)."),
    "B01": _m(
        "Fund-quarter where fewer than 95 pct of current-period wrapper leaf contexts carry a fair value (twins and acquisition-date contexts removed).",
        "OC:587-647",
        "int_source_row_position_has_fair_value (tests/int_source_row_position_has_fair_value.sql:2-5)",
        "invariant (error): a position context has one fair value dated at the period end", "by_name",
        "In the warehouse a context without a value is not a position; the analogous gap is a position context given the wrong role, which is not measured."),
    "C206": _m(
        "issuer_name contains 'Acquisition Date', 'Maturity Date', 'of Net Assets' or 'Debt Securities,'.", "CV:572-581",
        "int_text_name_finding N10 (models/intermediate/checks/int_text_name_constraint.sql:50,252)",
        "published issuer has a letter, no bracketed footnote number and no affiliation word", "by_name",
        "N10 does not test these dimension words. Label cutting is tested by N1 and N9, not this leak."),
    "E04": _m("Fund-quarter where nav_per_share x shares_outstanding differs from net_assets by more than 5 pct.",
              "OC:1267-1305", "none", "", "none", _FUND_FIN),
    "E07": _m(
        "Fund-quarter where the source position count (matched, mismatched, missing in reconciliation) differs from the output row count by more than 10 pct.",
        "OC:1319-1376", _ROLE, _ROLE_DEF, "planned_slice6",
        "Partial: a row list of undecided roles, not a count ratio; wrongly decided roles are not caught."),
    "F11": _m("Fund-quarter where nav_per_share x shares_outstanding differs from net_assets by more than 2 pct.",
              "pipeline/validate_fund_financials.py:308-317", "none", "", "none", _FUND_FIN),
    "F30": _m("Fund-quarter whose nav_per_share is at or below 0.01 or at or above 1000.",
              "pipeline/validate_fund_financials.py:357-358", "none", "", "none", _FUND_FIN),
    "PP02": _m(
        "Rows of one filing with the same normalised identity and the same numbers on two or more dimension paths (member-distinct and rate-distinct groups exempt).",
        "CV:1226-1230; pipeline/position_purity.py:225-304", "none", "", "none", _DUP_DIFF),
    "agentA_reference_uncorroborated": _m(
        "Identifier text gives a reference rate but the row has no tagged reference rate and no non-zero tagged spread (possible fixed loan).",
        "scripts/shadow_agent_a_engine.py:239-241", "none", "", "none",
        "Warehouse A1_spread_needs_reference_rate (int_text_rate_held) is the converse. No test found for a reference rate with no spread."),
    "agentA_spread_vs_xbrl": _m(
        "Spread parsed from the identifier text differs from the tagged basis_spread (SOFR reconciliation verdict as prior).",
        "scripts/shadow_agent_a_engine.py:188-200",
        "planned slice 6: printed number against tagged number (spec 2.4)", "not built", "planned_slice6",
        "The plan compares the printed page number with the tag; production compares the hidden member label with the tag. Today's spread unresolved values_differ (5) is two tags disagreeing, not text against tag."),
    "anchor_missing": _m(
        "Re-verify reason: the rate anchor's source fact is not found in the cached instance.",
        "pipeline/provenance_reverify.py:483-490,774", "none", "", "none",
        "Production re-verification of its own provenance; the warehouse reads values from the facts directly."),
    "fmt_principal_amount": _m(
        "principal_amount present and below 0, or above 1e11 when the currency is USD or blank.",
        "scripts/shadow_weak_engine.py:81-82,116-122", "none", "", "none",
        "The planned negative-value check names cost and fair value only."),
    "income_identity": _m(
        "Fund-quarter where net investment income differs from total investment income less expenses by more than 5 pct of income.",
        "scripts/shadow_identity_engine.py:373-386", "none", "", "none", _FUND_FIN),
    "A04": _m(
        "Fund-quarter where published fair value differs from investments_at_fair_value by more than 5 pct (cash-row basis rule; total-assets fallback band when no investments figure).",
        "OC:427-535", _SUM, _SUM_DEF, "same_test",
        "Tolerance: 500,000 USD absolute against 5 pct. No total-assets fallback; a missing filed total is listed. Same cash basis rule (the warehouse copied A04's)."),
    "C006": _m("BDC or HTML row missing accession_number.", "CV:312-319", "none", "", "none",
               "Structural: every warehouse row is keyed on accession and context (tests/int_source_row_key_unique.sql)."),
    "C301": _m("index_classification missing or not in the allowed list.", "CV:606-616",
               "int_class_position_has_category; int_text_class_values_in_list", "every published position has a category; every class value is in its seed list",
               "by_name", "Same intent on the warehouse's own class fields (category, lien, instrument_type). Production's three axes (index_classification, exposure_type, asset_class) are not produced by the warehouse."),
    "C303": _m("exposure_type missing or not DIRECT, FUND, LIQUID.", "CV:617-623",
               "int_class_position_has_category; int_text_class_values_in_list", "as C301", "by_name", "As C301."),
    "C304": _m("asset_class missing or not in the allowed list.", "CV:624-631",
               "int_class_position_has_category; int_text_class_values_in_list", "as C301", "by_name", "As C301."),
    "E01": _m("A04 re-tagged at 5 pct (published fair value against investments_at_fair_value).", "OC:1207-1223",
              _SUM, _SUM_DEF, "same_test", "As A04."),
    "F22": _m("Fund-quarter whose sum of pct_of_net_assets is below 50 or above 400.",
              "pipeline/validate_fund_financials.py:703-709", _PCT, "not built", "planned_slice6",
              "Range not fixed in the plan; see A07."),
    "X08": _m("fair_value below 5 pct of cost, both positive (INFO, track only since 2026-07-21).", "CV:776-783",
              "none", "", "none", "Production demoted it to track-only (CV:769-775)."),
    "field_coverage_drop": _m(
        "Fund-quarter where the share of rows carrying a field falls 20 points or more against the fund's previous quarter.",
        "scripts/shadow_identity_engine.py:430-436",
        "planned slice 6: lost-value guard (spec 2.3 item 8); concept set changed against the prior quarter", "not built", "planned_slice6",
        "The planned guard is per position (a value last quarter, none now); production's is a fund-level share per field. A quarter with many new positions behaves differently."),
    "fmt_principal_amount_usd": _m("principal_amount_usd present and outside 0 to 1e11.", "scripts/shadow_weak_engine.py:83,116-122",
                                   "none", "", "none", "As fmt_principal_amount."),
    "html_agg": _m(
        "Fund-quarter where the HTML-extracted fair value sum fails against companyfacts (skipped when the published rows are XBRL-only).",
        "scripts/shadow_adapter.py:289-301", _SUM, _SUM_DEF, "by_name",
        "The warehouse reads inline XBRL only and has no HTML lane; its sum check makes the same comparison for its own reading."),
    "nav_identity": _m("Fund-quarter where nav_per_share x shares_outstanding differs from net_assets by more than 2 pct.",
                       "scripts/shadow_identity_engine.py:365-372", "none", "", "none", _FUND_FIN),
}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--ledger", required=True, type=Path, help="production findings_ledger.csv")
    ap.add_argument("--batch", required=True, help="batch id of that ledger, e.g. b1116a")
    ap.add_argument("--out", type=Path,
                    default=Path(__file__).resolve().parents[2] / "docs" / "s0_rule_coverage_map.csv")
    args = ap.parse_args()

    docs = (Path(__file__).resolve().parents[2] / "docs").resolve()
    out = args.out.resolve()
    if docs not in out.parents:
        print("refusing to write outside %s: %s" % (docs, out))
        return 2

    mtime = datetime.fromtimestamp(os.path.getmtime(args.ledger)).isoformat(timespec="seconds")
    print("ledger %s (batch %s, modified %s)" % (args.ledger, args.batch, mtime))
    fund_of = dict(FUNDS)
    counts: dict[str, Counter] = defaultdict(Counter)
    status: dict[str, Counter] = defaultdict(Counter)
    states: dict[str, Counter] = defaultdict(Counter)
    engines: dict[str, set] = defaultdict(set)
    fv: dict[str, float] = defaultdict(float)
    fv_fund: dict[str, Counter] = defaultdict(Counter)
    fv_blank: Counter = Counter()
    n_all = n_five = 0
    csv.field_size_limit(10 ** 9)
    with open(args.ledger, newline="", encoding="utf-8-sig") as fh:
        for row in csv.DictReader(fh):
            n_all += 1
            cik = str(row.get("cik") or "").zfill(10)
            if cik not in fund_of:
                continue
            n_five += 1
            rule = row["rule_name"]
            counts[rule][fund_of[cik]] += 1
            status[rule][row.get("status") or "?"] += 1
            states[rule][row.get("state") or "?"] += 1
            engines[rule].add(row.get("engine") or "")
            raw = (row.get("fv_at_risk_m") or "").strip()
            if raw:
                fv[rule] += float(raw)
                fv_fund[rule][fund_of[cik]] += float(raw)
            else:
                fv_blank[rule] += 1
    print("rows read %d, rows on the five funds %d, rules %d" % (n_all, n_five, len(counts)))

    rows = []
    for rule in sorted(counts, key=lambda r: (-sum(counts[r].values()), r)):
        m = MAPPING.get(rule, {})
        total = sum(counts[rule].values())
        mix = "; ".join("%s=%d" % kv for kv in sorted(status[rule].items(), key=lambda kv: -kv[1]))
        mix += " | states: " + "; ".join("%s=%d" % kv for kv in sorted(states[rule].items(), key=lambda kv: -kv[1]))
        fvt = "%.2f" % fv[rule] if fv_blank[rule] < total else ""
        note = m.get("note", "")
        eng = "batch %s; engine %s" % (args.batch, ",".join(sorted(engines[rule])))
        if fvt:
            eng += "; fv_at_risk_m by fund: " + " ".join(
                "%s=%.2f" % (name, fv_fund[rule][name]) for _, name in FUNDS if fv_fund[rule][name])
        if fv_blank[rule] and fv_blank[rule] < total:
            eng += "; fv blank on %d of %d" % (fv_blank[rule], total)
        rows.append({
            "rule_id": rule,
            "what_it_flags": m.get("what_it_flags", ""),
            "prod_definition": m.get("prod_definition", ""),
            "findings_total": total,
            **{"findings_" + name: counts[rule][name] for _, name in FUNDS},
            "status_mix": mix,
            "fair_value_total": fvt,
            "warehouse_check": m.get("warehouse_check", ""),
            "warehouse_definition": m.get("warehouse_definition", ""),
            "grade": m.get("grade", ""),
            "difference": m.get("difference", ""),
            "note": (eng + ("; " + note if note else "")),
        })
        print("%-60s %5d  %s" % (rule, total, " ".join("%s=%d" % (n, counts[rule][n]) for _, n in FUNDS)))
    missing = [r["rule_id"] for r in rows if not r["grade"]]
    if missing:
        print("rules with no mapping yet: %d: %s" % (len(missing), ", ".join(missing)))
    unused = sorted(set(MAPPING) - set(counts))
    if unused:
        print("mapping entries with no finding in this ledger: %s" % ", ".join(unused))
    with open(out, "w", newline="", encoding="ascii") as fh:
        w = csv.DictWriter(fh, fieldnames=COLUMNS, lineterminator="\n")
        w.writeheader()
        w.writerows(rows)
    print("wrote %s (%d rules)" % (out, len(rows)))
    print("grades: %s" % dict(Counter(r["grade"] or "unmapped" for r in rows)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
