-- clearing_event.sql: the event log of the clearing loop (slice 7 Part 2 spec 3.2), one row per segment per attempt, read from the
-- files scripts/clearing/events.py writes (one per batch: <clearing_events_dir>/<batch>/events.jsonl). A VIEW: it shows a batch's rows
-- as soon as they are written. Field names in the file follow OpenTelemetry GenAI where one exists; here they are snake_case.
-- A broken line (a writer killed mid-line) is skipped, not an error; clearing_event_bad_line counts the skipped lines.
-- seconds_waiting is null when it was not measured: treat null as unknown, not 0.
{{ config(materialized='view', enabled=var('clearing_events_enabled', false)) }}
select
    event_id, batch_id, cik, finding_id, attempt, segment, name
    , cast(started_at as timestamp) as started_at, cast(ended_at as timestamp) as ended_at
    , seconds_working, seconds_waiting, outcome, error_class, error_detail
    , "gen_ai.provider.name" as provider, "gen_ai.request.model" as model_requested, "gen_ai.response.model" as model_served
    , "gen_ai.usage.input_tokens" as input_tokens, "gen_ai.usage.output_tokens" as output_tokens
    , "usage.cache_read_input_tokens" as cache_read_tokens, "usage.cache_creation_input_tokens" as cache_write_tokens
    , cost_usd, prompt_sha256, code_commit
from {{ clearing_event_source() }}
