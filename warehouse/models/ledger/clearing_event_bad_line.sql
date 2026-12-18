-- clearing_event_bad_line: per event file, the lines in it, the rows clearing_event read from it, and the difference (slice 7 Part 2
-- spec 3.2). A killed writer leaves a broken line; clearing_event skips it, and this view makes the skip visible
-- (tests/clearing_event_no_bad_lines.sql warns on it). Read by no model.
{{ config(materialized='view', enabled=var('clearing_events_enabled', false)) }}
with raw as (
    select filename as file, count(*) filter (where trim(line) <> '') as lines
    from (select filename, unnest(string_split(content, chr(10))) as line from read_text('{{ var("clearing_events_dir") }}/*/events.jsonl'))
    group by filename
),
good as (
    select filename as file, count(*) as rows from {{ clearing_event_source(true) }} group by filename
)
select raw.file, raw.lines, coalesce(good.rows, 0) as rows, raw.lines - coalesce(good.rows, 0) as bad_lines
from raw left join good on raw.file = good.file
