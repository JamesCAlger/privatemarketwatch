-- Slice 6 S5 industry rulings (2026-12-15): wh_fact_observation before and after the build. Part rows: every published row whose
-- industry or GICS column moved, by fund and the columns that moved. Part fv: fair value and rows per fund, before and after (must be
-- equal). The before copy is in the session's scratch folder (change the path to rerun). Read-only.
attach 'C:\Users\alger\AppData\Local\Temp\claude\be9193ded94737c2\bf2443c1-2488-473d-b112-598696890912\scratchpad\before\warehouse_before.duckdb' as b (read_only);
with bef as (select * from b.main.wh_fact_observation)
, aft as (select * from main.wh_fact_observation)
, j as (
    select coalesce(a.cik, x.cik) as cik
         , a.accession_number is null or x.accession_number is null as one_side
         , a.industry_as_filed is distinct from x.industry_as_filed as industry_as_filed_moved
         , a.industry_filled is distinct from x.industry_filled as industry_filled_moved
         , a.gics_sector_as_read is distinct from x.gics_sector_as_read as sector_moved
         , a.gics_industry_group_as_read is distinct from x.gics_industry_group_as_read as group_moved
         , a.gics_sub_industry_as_read is distinct from x.gics_sub_industry_as_read as sub_industry_moved
         , a.industry_filled is null as filled_now_empty
    from aft a
    full outer join bef x on x.accession_number = a.accession_number and x.src_context_id = a.src_context_id
)
select 'rows' as part, cik, cast(one_side as varchar) as one_side, cast(industry_as_filed_moved as varchar) as industry_as_filed_moved
     , cast(industry_filled_moved as varchar) as industry_filled_moved, cast(sector_moved as varchar) as sector_moved
     , cast(group_moved as varchar) as group_moved, cast(sub_industry_moved as varchar) as sub_industry_moved
     , cast(filled_now_empty as varchar) as filled_now_empty, count(*) as n, null::double as fv_before, null::double as fv_after
from j
where one_side or industry_as_filed_moved or industry_filled_moved or sector_moved or group_moved or sub_industry_moved
group by all
union all
select 'fv', coalesce(a.cik, x.cik), null, null, null, null, null, null, null
     , coalesce(a.n, 0) - coalesce(x.n, 0), x.fv, a.fv
from (select cik, count(*) as n, sum(fair_value) as fv from aft group by cik) a
full outer join (select cik, count(*) as n, sum(fair_value) as fv from bef group by cik) x on x.cik = a.cik
order by 1 desc, 2
