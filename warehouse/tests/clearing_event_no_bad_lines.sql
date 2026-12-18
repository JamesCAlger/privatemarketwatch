-- Slice 7 Part 2 fix round 1: a warning (not a failure) when an event file holds a line clearing_event could not read, so a skipped
-- line is never silent. Off with the event views (var clearing_events_enabled).
{{ config(severity='warn', enabled=var('clearing_events_enabled', false)) }}
select file, lines, rows, bad_lines from {{ ref('clearing_event_bad_line') }} where bad_lines > 0
