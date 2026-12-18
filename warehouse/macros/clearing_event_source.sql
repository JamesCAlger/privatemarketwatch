{#- clearing_event_source: the one place the event file's columns are listed (slice 7 Part 2 spec 3.2). Used by clearing_event and
    clearing_event_bad_line. ignore_errors skips a line that is not valid JSON or does not fit the types, so one broken line
    (a killed writer's partial line) does not fail the view. DuckDB turns such a line into an all-null row rather than dropping it, so the
    filter on the six always-present fields drops it; a line with one wrongly typed field keeps its row with that field null. clearing_event_bad_line counts what was skipped. -#}
{% macro clearing_event_source(with_filename=false) %}
(select * from read_json('{{ var("clearing_events_dir") }}/*/events.jsonl', format='newline_delimited', ignore_errors=true{% if with_filename %}, filename=true{% endif %}, columns={
    'event_id': 'VARCHAR', 'batch_id': 'VARCHAR', 'cik': 'VARCHAR', 'finding_id': 'VARCHAR', 'attempt': 'INTEGER',
    'segment': 'VARCHAR', 'name': 'VARCHAR', 'started_at': 'VARCHAR', 'ended_at': 'VARCHAR', 'seconds_working': 'DOUBLE',
    'seconds_waiting': 'DOUBLE', 'outcome': 'VARCHAR', 'error_class': 'VARCHAR', 'error_detail': 'VARCHAR',
    'gen_ai.provider.name': 'VARCHAR', 'gen_ai.request.model': 'VARCHAR', 'gen_ai.response.model': 'VARCHAR',
    'gen_ai.usage.input_tokens': 'BIGINT', 'gen_ai.usage.output_tokens': 'BIGINT', 'usage.cache_read_input_tokens': 'BIGINT',
    'usage.cache_creation_input_tokens': 'BIGINT', 'cost_usd': 'DOUBLE', 'prompt_sha256': 'VARCHAR', 'code_commit': 'VARCHAR'})
 where event_id is not null and batch_id is not null and segment is not null and outcome is not null
   and started_at is not null and ended_at is not null)
{% endmacro %}
