-- Owner rulings of 2026-11-30: cmp_class rows per result and cause, base snapshot (21c615b6) against the live build, every fund
-- together and per fund where the count moved.
attach '../scratch/2026-11-30_owner_rulings/base_21c615b6.duckdb' as base (read_only);
with o as (select cik, field, result, coalesce(cause, '') as cause, count(*) as n from base.main.cmp_class group by all),
n as (select cik, field, result, coalesce(cause, '') as cause, count(*) as n from main.cmp_class group by all),
j as (
    select coalesce(n.cik, o.cik) as cik, coalesce(n.field, o.field) as field, coalesce(n.result, o.result) as result
        , coalesce(n.cause, o.cause) as cause, coalesce(o.n, 0) as rows_old, coalesce(n.n, 0) as rows_new
    from n full join o using (cik, field, result, cause)
)
select 'all funds' as cik, field, result, cause, sum(rows_old) as rows_old, sum(rows_new) as rows_new
from j group by all having sum(rows_old) <> sum(rows_new)
union all
select cik, field, result, cause, rows_old, rows_new from j where rows_old <> rows_new
order by 1, 2, 3, 4
