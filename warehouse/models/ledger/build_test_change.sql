-- What changed between one full build and the one before it, per test (slice 7; spec section 11). Read from the history files
-- scripts/record_build.py writes after a full build (var build_history_dir). A VIEW on purpose: the file is written after the
-- build, so a table would always be one build behind. A test missing from a build's file passed with no count: 'clean'.
-- change: removed (clean after and named in the after build's removed list: the test is gone, not fixed), not_run (skipped after: a failure above it kept it from running), run_again (skipped before, not after), else
-- started (clean before), stopped (clean after), moved (status or count differs). The rows are tests and also any model or seed
-- whose status was error, fail or skipped. A failed build gives not_run rows, not tests that started failing or an empty view.
-- Off in the project until the folder holds a file (var build_history_enabled); the CI fixture turns it on.
{{ config(materialized='view', enabled=var('build_history_enabled', false)) }}
with build as (
    select built_at, tests, removed
    from read_json('{{ var("build_history_dir") }}/*.json', columns={
        'built_at': 'TIMESTAMP', 'tests': 'STRUCT(test_id VARCHAR, status VARCHAR, "count" BIGINT)[]',
        'removed': 'VARCHAR[]'})
)

, pair as (
    select built_at, previous_built_at, removed_after
    from (select built_at, removed as removed_after, lag(built_at) over (order by built_at) as previous_built_at from build)
    where previous_built_at is not null
)

, result as (
    select built_at, t.test_id, t.status, t."count" as n
    from (select built_at, unnest(tests) as t from build)
)

, side as (
    select p.built_at, p.previous_built_at, p.removed_after, r.test_id, 'before' as side, r.status, r.n
    from pair p join result r on r.built_at = p.previous_built_at
    union all
    select p.built_at, p.previous_built_at, p.removed_after, r.test_id, 'after', r.status, r.n
    from pair p join result r on r.built_at = p.built_at
)

, compared as (
    select
        built_at
        , previous_built_at
        , max(removed_after) as removed_after
        , test_id
        , coalesce(max(status) filter (where side = 'before'), 'clean') as status_before
        , coalesce(max(n) filter (where side = 'before'), 0) as count_before
        , coalesce(max(status) filter (where side = 'after'), 'clean') as status_after
        , coalesce(max(n) filter (where side = 'after'), 0) as count_after
    from side
    group by built_at, previous_built_at, test_id
)

select
    *
    , case when status_after = 'clean' and list_contains(coalesce(removed_after, []), test_id) then 'removed'
           when status_after = 'skipped' then 'not_run' when status_before = 'skipped' then 'run_again'
           when status_before = 'clean' then 'started' when status_after = 'clean' then 'stopped' else 'moved' end as change
from compared
where status_before <> status_after or count_before <> count_after
