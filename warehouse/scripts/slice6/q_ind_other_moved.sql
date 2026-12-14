-- Slice 6 S5 industry rulings (2026-12-15): the other readers of the fill, before and after the build. Part share: fund-dates of
-- int_industry_fund_period_share whose filled or text-sector share moved. Part fact_observation: rows of the production-sourced mart
-- whose warehouse industry columns (wh_*) moved. The before copy is in the session's scratch folder (change the path to rerun).
-- Read-only.
attach 'C:\Users\alger\AppData\Local\Temp\claude\be9193ded94737c2\bf2443c1-2488-473d-b112-598696890912\scratchpad\before\warehouse_before.duckdb' as b (read_only);
select 'share' as part, a.cik, cast(a.report_date as varchar) as report_date
     , round(x.industry_share_filled, 6) as before_filled, round(a.industry_share_filled, 6) as after_filled
     , round(x.industry_share_text_sector, 6) as before_sector, round(a.industry_share_text_sector, 6) as after_sector
     , null::bigint as n
from main.int_industry_fund_period_share a
join b.main.int_industry_fund_period_share x on x.cik = a.cik and x.report_date = a.report_date
where a.industry_share_filled is distinct from x.industry_share_filled
   or a.industry_share_text_sector is distinct from x.industry_share_text_sector
union all
select 'fact_observation', coalesce(a.cik, x.cik), null, null, null, null, null, count(*)
from main.fact_observation a
full outer join b.main.fact_observation x on x.position_id = a.position_id and x.report_date = a.report_date
where a.wh_industry_filled is distinct from x.wh_industry_filled
group by all
order by 1, 2, 3
