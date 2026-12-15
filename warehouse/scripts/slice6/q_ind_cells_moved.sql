-- Slice 6 S5 industry rulings (2026-12-15): every cell of int_observation_field before and after the build. The before copy is a file
-- copy of target/warehouse.duckdb taken before the selective build (path below: the session's scratch folder; change it to rerun).
-- One row per field, change kind and fund: what moved (value, status, reason, rule id, correction id, status class, grade, or a row in
-- one table only), with the before and after status and class, and how many cells. Read-only.
attach 'C:\Users\alger\AppData\Local\Temp\claude\be9193ded94737c2\bf2443c1-2488-473d-b112-598696890912\scratchpad\before\warehouse_before.duckdb' as b (read_only);
with bef as (select * from b.main.int_observation_field)
, aft as (select * from main.int_observation_field)
, moved as (
    select coalesce(a.cik, x.cik) as cik, coalesce(a.field, x.field) as field
         , case when a.accession is null then 'before_only' when x.accession is null then 'after_only' else 'both' end as presence
         , a.value is distinct from x.value as value_moved
         , a.status is distinct from x.status as status_moved
         , a.reason is distinct from x.reason as reason_moved
         , a.rule_id is distinct from x.rule_id as rule_moved
         , a.correction_id is distinct from x.correction_id as correction_moved
         , a.status_class is distinct from x.status_class as class_moved
         , a.grade is distinct from x.grade as grade_moved
         , coalesce(x.status, '-') || ' -> ' || coalesce(a.status, '-') as status_change
         , coalesce(x.status_class, '-') || ' -> ' || coalesce(a.status_class, '-') as class_change
         , coalesce(x.reason, '-') as reason_before
    from aft a
    full outer join bef x on x.accession = a.accession and x.context_id = a.context_id and x.field = a.field
    where a.accession is null or x.accession is null
       or a.value is distinct from x.value or a.status is distinct from x.status or a.reason is distinct from x.reason
       or a.rule_id is distinct from x.rule_id or a.correction_id is distinct from x.correction_id
       or a.status_class is distinct from x.status_class or a.grade is distinct from x.grade
)
select field, cik, presence, value_moved, status_moved, reason_moved, rule_moved, correction_moved, class_moved, grade_moved
     , status_change, class_change, reason_before, count(*) as cells
from moved
group by all
order by field, cik, cells desc
