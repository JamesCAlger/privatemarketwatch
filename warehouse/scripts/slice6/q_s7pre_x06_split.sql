-- Slice 6, before S7 (2026-12-15): the X06 rows (int_value_ratio_detail, group principal_usd_over_fair_value) per fund, split by whether
-- the position carries the unfunded-commitment footnote status (int_position_status, status_code unfunded). The footnote status is
-- unchecked (slice F: read, no check, not published): it sorts rows and excuses none. Rows, positions on the fund's latest date with a
-- row, fair value. Before the split is built the detail holds one X06 group; after it, the two groups of the split. Read-only.
with x as (
    select d.cik, d.report_date, d.accession, d.context_id, d.fair_value
        , exists (select 1 from main.int_position_status s where s.accession = d.accession and s.context_id = d.context_id
                  and s.status_code = 'unfunded') as unfunded_status
    from main.int_value_ratio_detail d
    where d.group_id like 'principal_usd_over_fair_value%'
)
select cik, unfunded_status, count(*) as rows, min(report_date) as first_date, max(report_date) as latest_date
    , round(sum(fair_value) / 1e6, 2) as fv_all_musd
from x
group by all
union all
select '(all)', unfunded_status, count(*), min(report_date), max(report_date), round(sum(fair_value) / 1e6, 2)
from x
group by all
order by 1, 2
