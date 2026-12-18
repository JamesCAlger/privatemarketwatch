-- clearing_event_finding_summary: one row per finding per batch, what its attempts cost and where they stopped (slice 7 Part 2
-- spec 3.2). The last event is the latest ended_at, ties broken by attempt, then event_id. seconds_waiting sums the events where it was
-- measured (null: unknown, not 0). Events with no finding (baseline and full builds, picks) are not here. Read by no model.
{{ config(materialized='view', enabled=var('clearing_events_enabled', false)) }}
select
    batch_id, finding_id
    , sum(seconds_working) as seconds_working
    , sum(seconds_waiting) as seconds_waiting
    , count(seconds_waiting) as events_waiting_measured
    , sum(cost_usd) as cost_usd
    , max(attempt) as attempts
    , max_by(segment, (ended_at, attempt, event_id)) as last_segment
    , max_by(outcome, (ended_at, attempt, event_id)) as last_outcome
from {{ ref('clearing_event') }}
where finding_id is not null
group by batch_id, finding_id
