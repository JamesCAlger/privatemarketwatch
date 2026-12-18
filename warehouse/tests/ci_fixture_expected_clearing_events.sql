-- Slice 7 Part 2 Task 5: the CI fixture's event log (ci/fixture/runs/b-fixture/events.jsonl, 8 lines, and ci/fixture/runs/b-broken, one
-- good line and one broken line). Expects exactly: 8 event rows in b-fixture (9 in all); one broken line, counted by
-- clearing_event_bad_line; the baseline row has no finding (a baseline build is once per batch and fund); trial_build: 2 events, 1000 s
-- working, failure rate 0.5, 120 s waiting measured on 1 event; gate F1 has waiting measured as 0.0 and gate F3 has it unknown (null);
-- finding c:f1: 2 attempts, last segment trial_build, last outcome error; finding c:f2: cost 0.05; the judge row's tokens and models in
-- the right columns. Runs only in the fixture build (var ci_fixture). When the views are off (var clearing_events_enabled false) the
-- test fails on purpose: a test that read a disabled model would drop out of the build unseen (dbt only warns about a ref to a model
-- that does not exist and drops the test), so ci/run_fixture_build.py also checks that this test ran and passed.
-- It reads no model when the views are off, so ci/run_fixture_build.py selects it by path.
{{ config(enabled=var('ci_fixture', false)) }}
{% if var('clearing_events_enabled', false) %}
with got as (
    select 'event_rows' as k, cast(count(*) as double) as v from {{ ref('clearing_event') }} where batch_id = 'b-fixture'
    union all select 'all_rows', cast(count(*) as double) from {{ ref('clearing_event') }}
    union all select 'bad_lines', cast(sum(bad_lines) as double) from {{ ref('clearing_event_bad_line') }}
    union all select 'null_finding_rows', cast(count(*) as double) from {{ ref('clearing_event') }} where batch_id = 'b-fixture' and finding_id is null
    union all select 'baseline_rows_without_finding', cast(count(*) as double) from {{ ref('clearing_event') }} where segment = 'baseline_build' and finding_id is null
    union all select 'trial_events', cast(events as double) from {{ ref('clearing_event_segment_summary') }} where segment = 'trial_build'
    union all select 'trial_failure_rate', failure_rate from {{ ref('clearing_event_segment_summary') }} where segment = 'trial_build'
    union all select 'trial_working', seconds_working from {{ ref('clearing_event_segment_summary') }} where segment = 'trial_build'
    union all select 'trial_waiting', seconds_waiting from {{ ref('clearing_event_segment_summary') }} where segment = 'trial_build'
    union all select 'trial_waiting_measured', cast(events_waiting_measured as double) from {{ ref('clearing_event_segment_summary') }} where segment = 'trial_build'
    union all select 'gate_f1_waiting', seconds_waiting from {{ ref('clearing_event_segment_summary') }} where segment = 'gate' and name = 'F1'
    union all select 'gate_f1_waiting_measured', cast(events_waiting_measured as double) from {{ ref('clearing_event_segment_summary') }} where segment = 'gate' and name = 'F1'
    union all select 'gate_f3_waiting_is_null', cast(seconds_waiting is null as double) from {{ ref('clearing_event_segment_summary') }} where segment = 'gate' and name = 'F3'
    union all select 'gate_f3_waiting_measured', cast(events_waiting_measured as double) from {{ ref('clearing_event_segment_summary') }} where segment = 'gate' and name = 'F3'
    union all select 'f1_attempts', cast(attempts as double) from {{ ref('clearing_event_finding_summary') }} where finding_id = 'c:f1'
    union all select 'f1_last_segment_trial_build', cast(last_segment = 'trial_build' as double) from {{ ref('clearing_event_finding_summary') }} where finding_id = 'c:f1'
    union all select 'f1_last_outcome_error', cast(last_outcome = 'error' as double) from {{ ref('clearing_event_finding_summary') }} where finding_id = 'c:f1'
    union all select 'f2_cost', cost_usd from {{ ref('clearing_event_finding_summary') }} where finding_id = 'c:f2'
    union all select 'judge_input_tokens', cast(input_tokens as double) from {{ ref('clearing_event') }} where segment = 'judge'
    union all select 'judge_output_tokens', cast(output_tokens as double) from {{ ref('clearing_event') }} where segment = 'judge'
    union all select 'judge_working', seconds_working from {{ ref('clearing_event') }} where segment = 'judge'
    union all select 'judge_model_served_ok', cast(model_served = 'model-fixture' and model_requested = 'model-asked' and provider = 'anthropic' as double) from {{ ref('clearing_event') }} where segment = 'judge'
    union all select 'baseline_working', seconds_working from {{ ref('clearing_event') }} where segment = 'baseline_build'
),
expected as (
    select * from (values
        ('event_rows', 8.0), ('all_rows', 9.0), ('bad_lines', 1.0), ('null_finding_rows', 1.0), ('baseline_rows_without_finding', 1.0),
        ('trial_events', 2.0), ('trial_failure_rate', 0.5), ('trial_working', 1000.0), ('trial_waiting', 120.0), ('trial_waiting_measured', 1.0),
        ('gate_f1_waiting', 0.0), ('gate_f1_waiting_measured', 1.0), ('gate_f3_waiting_is_null', 1.0), ('gate_f3_waiting_measured', 0.0),
        ('f1_attempts', 2.0), ('f1_last_segment_trial_build', 1.0), ('f1_last_outcome_error', 1.0), ('f2_cost', 0.05),
        ('judge_input_tokens', 1000.0), ('judge_output_tokens', 200.0), ('judge_working', 30.0), ('judge_model_served_ok', 1.0),
        ('baseline_working', 600.0)
    ) as t(k, v)
)
select coalesce(e.k, g.k) as k, e.v as expected, g.v as got
from expected e full join got g on e.k = g.k
where e.v is null or g.v is null or abs(e.v - g.v) > 1e-9
{% else %}
select 'clearing_events_enabled is false: the event views are off, so nothing is checked' as problem
{% endif %}
