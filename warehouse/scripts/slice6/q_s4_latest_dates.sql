-- Slice 6 S4 design: each fund's latest report date with a published position, and the published positions and
-- fair value there (the basis of every "latest" column in s4_reasons_design.md). Read-only.
with l as (
    select cik, max(report_date) as last_date from main.int_row_corrected where is_published group by all
)
select o.cik, l.last_date, count(*) filter (where o.report_date = l.last_date) as latest_positions
     , round(sum(o.fair_value) filter (where o.report_date = l.last_date) / 1e6, 1) as fv_latest_musd
     , count(*) as all_positions
from main.int_observation o join l using (cik)
group by all
order by 1
