-- clearing_event_segment_summary: where the clearing loop's time and money go, per segment and name (slice 7 Part 2 spec 3.2).
-- seconds_waiting is the sum over the events where it was measured (null if none was); events_waiting_measured counts them: a null
-- is unknown, not 0. Read by no model. Switched off with clearing_event (var clearing_events_enabled).
{{ config(materialized='view', enabled=var('clearing_events_enabled', false)) }}
select
    segment, name
    , count(*) as events
    , sum(seconds_working) as seconds_working
    , avg(seconds_working) as seconds_working_avg
    , sum(seconds_waiting) as seconds_waiting
    , count(seconds_waiting) as events_waiting_measured
    , sum(cost_usd) as cost_usd
    , sum(input_tokens) as input_tokens, sum(output_tokens) as output_tokens
    , sum(cache_read_tokens) as cache_read_tokens, sum(cache_write_tokens) as cache_write_tokens
    , avg(case when outcome in ('fail', 'error') then 1.0 else 0.0 end) as failure_rate
    , count(*) filter (where outcome = 'error') as errors
from {{ ref('clearing_event') }}
group by segment, name
