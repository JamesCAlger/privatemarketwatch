-- Slice 7 Part 2 Task 5: the CI fixture's event log (ci/fixture/runs/b-fixture/events.jsonl, 8 lines). Expects exactly: 8 event rows;
-- trial_build: 2 events, failure rate 0.5, 120 s waiting; finding c:f1: 2 attempts, last segment trial_build, last outcome error;
-- finding c:f2: cost 0.05. Runs only in the fixture build (var ci_fixture). When the views are off (var clearing_events_enabled
-- false) the test fails on purpose: a test that read a disabled model would drop out of the build unseen.
-- It reads no model when the views are off, so ci/run_fixture_build.py selects it by path.
{{ config(enabled=var('ci_fixture', false)) }}
{% if var('clearing_events_enabled', false) %}
with got as (
    select 'event_rows' as k, cast(count(*) as double) as v from {{ ref('clearing_event') }}
    union all select 'trial_events', cast(events as double) from {{ ref('clearing_event_segment_summary') }} where segment = 'trial_build'
    union all select 'trial_failure_rate', failure_rate from {{ ref('clearing_event_segment_summary') }} where segment = 'trial_build'
    union all select 'trial_waiting', seconds_waiting from {{ ref('clearing_event_segment_summary') }} where segment = 'trial_build'
    union all select 'f1_attempts', cast(attempts as double) from {{ ref('clearing_event_finding_summary') }} where finding_id = 'c:f1'
    union all select 'f1_last_segment_trial_build', cast(last_segment = 'trial_build' as double) from {{ ref('clearing_event_finding_summary') }} where finding_id = 'c:f1'
    union all select 'f1_last_outcome_error', cast(last_outcome = 'error' as double) from {{ ref('clearing_event_finding_summary') }} where finding_id = 'c:f1'
    union all select 'f2_cost', cost_usd from {{ ref('clearing_event_finding_summary') }} where finding_id = 'c:f2'
),
expected as (
    select * from (values
        ('event_rows', 8.0), ('trial_events', 2.0), ('trial_failure_rate', 0.5), ('trial_waiting', 120.0),
        ('f1_attempts', 2.0), ('f1_last_segment_trial_build', 1.0), ('f1_last_outcome_error', 1.0), ('f2_cost', 0.05)
    ) as t(k, v)
)
select coalesce(e.k, g.k) as k, e.v as expected, g.v as got
from expected e full join got g on e.k = g.k
where e.v is null or g.v is null or abs(e.v - g.v) > 1e-9
{% else %}
select 'clearing_events_enabled is false: the event views are off, so nothing is checked' as problem
{% endif %}
