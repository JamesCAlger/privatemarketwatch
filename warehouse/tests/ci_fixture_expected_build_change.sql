-- Slice 7 Task 6: the CI fixture's build history (ci/fixture/build_history, two files). t1 passes at 7 and then at 8 (moved), t2
-- fails and is then gone from the run and listed in removed (removed), t3 is clean and then warns (started), t4 passes at 5 both times (no row). Fix round 1: t5 is clean and then skipped (not_run), t6 skipped and then clean (run_again), t7 skipped and then passes at 3 (run_again), t8 fails and is then skipped (not_run), seed s1 errors and is then clean (stopped). Fails on any
-- difference in either direction. Runs only in the fixture build (var ci_fixture). When the view is switched off (var
-- build_history_enabled false) the test fails on purpose: a test that read a disabled model would drop out of the build unseen.
-- It reads no model when the view is off, so ci/run_fixture_build.py selects it by path.
{{ config(enabled=var('ci_fixture', false)) }}
{% if var('build_history_enabled', false) %}
with expected as (
    select * from (values
        ('test.warehouse.t1', 'moved'),
        ('test.warehouse.t2', 'removed'),
        ('test.warehouse.t3', 'started'),
        ('test.warehouse.t5', 'not_run'),
        ('test.warehouse.t6', 'run_again'),
        ('test.warehouse.t7', 'run_again'),
        ('test.warehouse.t8', 'not_run'),
        ('seed.warehouse.s1', 'stopped')
    ) as t(test_id, change)
)

, missing as (
    select 'missing' as problem, test_id, change from expected
    except select 'missing', test_id, change from {{ ref('build_test_change') }}
)

, extra as (
    select 'extra' as problem, test_id, change from {{ ref('build_test_change') }}
    except select 'extra', test_id, change from expected
)

select * from missing
union all
select * from extra
{% else %}
select 'build_test_change is switched off' as problem, '-' as test_id, '-' as change
{% endif %}
