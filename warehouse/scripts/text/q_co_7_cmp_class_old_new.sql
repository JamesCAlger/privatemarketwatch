-- Owner rulings of 2026-11-30: cmp_class old -> new (base snapshot at 21c615b6 against the live build), one row per changed
-- (fund, field, old result and cause, new result and cause, old and new value here) with the rows that moved. A row is
-- (accession, context_id, field). Unchanged rows are not shown.
attach '../scratch/2026-11-30_owner_rulings/base_21c615b6.duckdb' as base (read_only);
with o as (select * from base.main.cmp_class),
n as (select * from main.cmp_class)
select coalesce(n.cik, o.cik) as cik, coalesce(n.field, o.field) as field
    , coalesce(o.result, '(none)') || ' / ' || coalesce(o.cause, '') as old_result_cause
    , coalesce(n.result, '(none)') || ' / ' || coalesce(n.cause, '') as new_result_cause
    , coalesce(o.value_here, '') || ' -> ' || coalesce(n.value_here, '') as value_here
    , coalesce(n.value_production, o.value_production, '') as value_production
    , count(*) as rows_moved
from n full join o using (accession, context_id, field)
where o.result is distinct from n.result or o.cause is distinct from n.cause or o.value_here is distinct from n.value_here
group by all
order by cik, field, rows_moved desc
