-- Slice 6 S5 (2026-12-14): every absent all-in rate or spread on a drawn loan per group and fund (int_absent_rate_group), whether the
-- group is a ledger finding, positions, positions and fair value (USD m) on the fund's own latest date. Read-only.
with last as (
    select cik, max(report_date) as last_date from main.int_row_corrected where is_published group by all
)
select g.field, g.rank, g.group_id, g.kind, g.in_ledger, g.cik, count(*) as positions
     , count(*) filter (where g.report_date = l.last_date) as latest_positions
     , round(coalesce(sum(g.fair_value) filter (where g.report_date = l.last_date), 0) / 1e6, 1) as fv_latest_musd
from main.int_absent_rate_group g
join last l on l.cik = g.cik
group by all
order by 1, 2, 6
