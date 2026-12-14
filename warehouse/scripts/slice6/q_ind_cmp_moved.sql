-- Slice 6 S5 industry rulings (2026-12-15): cmp_industry rows per fund, field, status and cause, before and after the build, where the
-- count differs; and int_industry_gics status per fund before and after. The before copy is in the session's scratch folder (change
-- the path to rerun). Read-only.
attach 'C:\Users\alger\AppData\Local\Temp\claude\be9193ded94737c2\bf2443c1-2488-473d-b112-598696890912\scratchpad\before\warehouse_before.duckdb' as b (read_only);
with a as (select cik, field, status, coalesce(cause, '-') as cause, count(*) as n from main.cmp_industry group by all)
, x as (select cik, field, status, coalesce(cause, '-') as cause, count(*) as n from b.main.cmp_industry group by all)
, ga as (select cik, gics_status, count(*) as n from main.int_industry_gics group by all)
, gx as (select cik, gics_status, count(*) as n from b.main.int_industry_gics group by all)
select 'cmp_industry' as part, coalesce(a.cik, x.cik) as cik, coalesce(a.field, x.field) as field, coalesce(a.status, x.status) as status
     , coalesce(a.cause, x.cause) as cause, coalesce(x.n, 0) as before_n, coalesce(a.n, 0) as after_n
from a
full outer join x on x.cik = a.cik and x.field = a.field and x.status = a.status and x.cause = a.cause
where coalesce(a.n, 0) <> coalesce(x.n, 0)
union all
select 'gics_status', coalesce(ga.cik, gx.cik), null, coalesce(ga.gics_status, gx.gics_status), null, coalesce(gx.n, 0), coalesce(ga.n, 0)
from ga
full outer join gx on gx.cik = ga.cik and gx.gics_status = ga.gics_status
where coalesce(ga.n, 0) <> coalesce(gx.n, 0)
order by 1, 2, 3, 4, 5
