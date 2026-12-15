-- Slice 6 S6 (2026-12-14): three example rows per check and group of the design checks: the largest by absolute fair value (ties by
-- latest date). The example text is the detail model's own. Read-only.
with d as (
    select 'rate_bound' as chk, cik, report_date, group_id, fair_value, example from int_rate_bound_detail
    union all select 'page_tag_differs', cik, report_date, group_id, fair_value, example from int_page_tag_differs_detail
    union all select 'concept_set_changed', cik, report_date, group_id, concept_fair_value, example from int_concept_set_changed_detail
    union all select 'rate_legs', cik, report_date, group_id, fair_value, example from int_rate_legs_detail
    union all select 'negative_value', cik, report_date, group_id, fair_value, example from int_negative_value_detail
    union all select 'value_ratio', cik, report_date, group_id, fair_value, example from int_value_ratio_detail
    union all select 'foreign_unit', cik, report_date, group_id, fair_value, example from int_foreign_unit_detail
    union all select 'equity_shares', cik, report_date, group_id, fair_value, example from int_equity_shares_detail
    union all select 'past_maturity_accruing', cik, report_date, group_id, fair_value, example from int_past_maturity_accruing_detail
)
select chk, group_id, cik, report_date, round(fair_value / 1e6, 2) as fv_musd, example
from (select *, row_number() over (partition by chk, group_id order by abs(coalesce(fair_value, 0)) desc, report_date desc, example) as rn from d)
where rn <= 3
order by chk, group_id, rn
