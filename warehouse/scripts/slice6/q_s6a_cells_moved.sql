-- Slice 6 S6a (2026-12-14): every cell of int_observation_field before and after the page-over-tag rule. The before copy is a file copy
-- of target/warehouse.duckdb taken before the selective build (path below: the session's scratch folder; change it to rerun). Part 1:
-- per field, status and status class, the rows before and after. Part 2: every row whose value, status, reason, rule id or correction
-- id differs, or that is in one table only. Read-only.
attach 'C:\Users\alger\AppData\Local\Temp\claude\be9193ded94737c2\bf2443c1-2488-473d-b112-598696890912\scratchpad\before\warehouse_before.duckdb' as b (read_only);
with bef as (select * from b.main.int_observation_field)
, aft as (select * from main.int_observation_field)
, moved as (
    select coalesce(a.cik, x.cik) as cik, coalesce(a.report_date, x.report_date) as report_date
         , coalesce(a.context_id, x.context_id) as context_id, coalesce(a.field, x.field) as field
         , x.value as value_before, a.value as value_after, x.status as status_before, a.status as status_after
         , x.reason as reason_before, a.reason as reason_after, x.rule_id as rule_before, a.rule_id as rule_after
         , x.correction_id as correction_before, a.correction_id as correction_after
    from aft a
    full outer join bef x on x.accession = a.accession and x.context_id = a.context_id and x.field = a.field
    where a.accession is null or x.accession is null
       or a.value is distinct from x.value or a.status is distinct from x.status or a.reason is distinct from x.reason
       or a.rule_id is distinct from x.rule_id or a.correction_id is distinct from x.correction_id
       or a.status_class is distinct from x.status_class
)
select 'moved' as part, cik, cast(report_date as varchar) as report_date, context_id, field, value_before, value_after
     , status_before || ' -> ' || status_after as status, reason_before || ' -> ' || reason_after as reason
     , coalesce(rule_before, '-') || ' -> ' || coalesce(rule_after, '-') as rule_id
     , coalesce(correction_before, '-') || ' -> ' || coalesce(correction_after, '-') as correction_id
from moved
union all
select 'totals', null, null, null, field, cast(count(*) filter (where src = 'b') as varchar), cast(count(*) filter (where src = 'a') as varchar)
     , status_class, null, null, null
from (select 'b' as src, field, status_class from bef union all select 'a', field, status_class from aft)
where field in ('interest_rate', 'interest_rate_cash', 'interest_rate_kind')
group by field, status_class
order by 1 desc, 2, 3, 4, 5
