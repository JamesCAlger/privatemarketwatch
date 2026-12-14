-- Slice 6 S6 (2026-12-14): the design checks per check, group and fund: detail rows, draft findings, rows on the fund's own latest
-- report date (the latest date with a published position) and their fair value (USD m), fair value over all dates (USD m). Fund-level
-- checks (concept_set_changed, equity_shares) count fund-dates as rows and their positions column as positions. Read-only.
with latest as (select cik, max(report_date) as latest_date from int_row_corrected where is_published group by cik)
, d as (
    select 'rate_bound' as chk, cik, report_date, group_id, fair_value, 1 as positions from int_rate_bound_detail
    union all select 'page_tag_differs', cik, report_date, group_id, fair_value, 1 from int_page_tag_differs_detail
    union all select 'concept_set_changed', cik, report_date, group_id, fair_value, positions from int_concept_set_changed_detail
    union all select 'rate_legs', cik, report_date, group_id, fair_value, 1 from int_rate_legs_detail
    union all select 'negative_value', cik, report_date, group_id, fair_value, 1 from int_negative_value_detail
    union all select 'value_ratio', cik, report_date, group_id, fair_value, 1 from int_value_ratio_detail
    union all select 'foreign_unit', cik, report_date, group_id, fair_value, 1 from int_foreign_unit_detail
    union all select 'equity_shares', cik, report_date, group_id, fair_value, positions from int_equity_shares_detail
    union all select 'past_maturity_accruing', cik, report_date, group_id, fair_value, 1 from int_past_maturity_accruing_detail
)
, f as (
    select 'rate_bound' as chk, cik, group_id from int_rate_bound_finding_draft
    union all select 'page_tag_differs', cik, group_id from int_page_tag_differs_finding_draft
    union all select 'concept_set_changed', cik, group_id from int_concept_set_changed_finding_draft
    union all select 'rate_legs', cik, group_id from int_rate_legs_finding_draft
    union all select 'negative_value', cik, group_id from int_negative_value_finding_draft
    union all select 'value_ratio', cik, group_id from int_value_ratio_finding_draft
    union all select 'foreign_unit', cik, group_id from int_foreign_unit_finding_draft
    union all select 'equity_shares', cik, group_id from int_equity_shares_finding_draft
    union all select 'past_maturity_accruing', cik, group_id from int_past_maturity_accruing_finding_draft
)
, fc as (select chk, cik, group_id, count(*) as findings from f group by all)
, dc as (
    select d.chk, d.cik, d.group_id, count(*) as rows, sum(d.positions) as positions
         , count(*) filter (where d.report_date = l.latest_date) as rows_latest
         , round(coalesce(sum(d.fair_value) filter (where d.report_date = l.latest_date), 0) / 1e6, 1) as fv_latest_musd
         , round(coalesce(sum(d.fair_value), 0) / 1e6, 1) as fv_all_musd
    from d join latest l on l.cik = d.cik
    group by all
)
select dc.chk, dc.group_id, dc.cik, dc.rows, dc.positions, fc.findings, dc.rows_latest, dc.fv_latest_musd, dc.fv_all_musd
from dc left join fc using (chk, cik, group_id)
union all
select chk, '(all)', '(all)', sum(rows), sum(positions), (select count(*) from f where f.chk = dc.chk), sum(rows_latest)
     , round(sum(fv_latest_musd), 1), round(sum(fv_all_musd), 1)
from dc group by chk
order by 1, 2, 3
