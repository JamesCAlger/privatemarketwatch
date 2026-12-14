-- Slice 6, before S7 (2026-12-15): the findings of the twelve sources that entered the ledger, per check, group, kind and fund: findings and
-- rows (positions; the fund-level checks count the positions their detail sizes) and fair value (USD m; fair_value_latest on each
-- finding's own latest date). Read-only.
with f as (
    select 'rate_bound' as check_id, cik, group_id, group_kind, group_version, positions, fair_value_latest, fair_value_all from main.int_rate_bound_finding
    union all
    select 'page_tag_differs' as check_id, cik, group_id, group_kind, group_version, positions, fair_value_latest, fair_value_all from main.int_page_tag_differs_finding
    union all
    select 'concept_set_changed' as check_id, cik, group_id, group_kind, group_version, positions, fair_value_latest, fair_value_all from main.int_concept_set_changed_finding
    union all
    select 'rate_legs' as check_id, cik, group_id, group_kind, group_version, positions, fair_value_latest, fair_value_all from main.int_rate_legs_finding
    union all
    select 'negative_value' as check_id, cik, group_id, group_kind, group_version, positions, fair_value_latest, fair_value_all from main.int_negative_value_finding
    union all
    select 'value_ratio' as check_id, cik, group_id, group_kind, group_version, positions, fair_value_latest, fair_value_all from main.int_value_ratio_finding
    union all
    select 'foreign_unit' as check_id, cik, group_id, group_kind, group_version, positions, fair_value_latest, fair_value_all from main.int_foreign_unit_finding
    union all
    select 'equity_shares' as check_id, cik, group_id, group_kind, group_version, positions, fair_value_latest, fair_value_all from main.int_equity_shares_finding
    union all
    select 'past_maturity_accruing' as check_id, cik, group_id, group_kind, group_version, positions, fair_value_latest, fair_value_all from main.int_past_maturity_accruing_finding
    union all
    select 'unresolved_row' as check_id, cik, group_id, group_kind, group_version, positions, fair_value_latest, fair_value_all from main.int_unresolved_row_finding
    union all
    select 'correction_not_applied' as check_id, cik, group_id, group_kind, group_version, positions, fair_value_latest, fair_value_all from main.int_correction_not_applied_finding
    union all
    select 'status_tag_only' as check_id, cik, group_id, group_kind, group_version, positions, fair_value_latest, fair_value_all from main.int_status_tag_only_finding
)

select check_id, group_id, group_kind, group_version, cik, count(*) as findings, sum(positions) as rows
    , round(sum(fair_value_latest) / 1e6, 1) as fv_latest_musd, round(sum(fair_value_all) / 1e6, 1) as fv_all_musd
from f
group by all
order by 1, 2, 5
