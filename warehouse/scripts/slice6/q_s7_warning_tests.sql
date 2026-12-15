-- Slice 6 S7 (2026-12-15): the data tests of a test run (dbt test --exclude resource_type:unit_test) by status, and every test that
-- warned with its count. Reads the run's run_results.json, copied to the session scratch folder after the run (change the path to
-- rerun). The test name is the last part of the unique id. Read-only.
with r as (
    select unnest(results) as x
    from read_json('C:\Users\alger\AppData\Local\Temp\claude\be9193ded94737c2\bf2443c1-2488-473d-b112-598696890912\scratchpad\run_results_before.json',
                   maximum_object_size = 20000000)
)
, t as (
    select regexp_extract(x.unique_id, '^test\.warehouse\.([^.]+)', 1) as test_name, x.status as status, x.failures as failures
    from r
)
select 'status' as kind, status as test_name, count(*) as failures from t group by status
union all
select 'warn', test_name, failures from t where status = 'warn'
order by 1, 2
