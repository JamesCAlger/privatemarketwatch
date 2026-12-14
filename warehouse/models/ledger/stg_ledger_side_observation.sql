-- Slice 6 S10c (2026-12-15): the side-observations store, one row per line of ledger/side_observations.jsonl (var
-- ledger_side_observations_file), written only by ledger/record_observation.py (contract: ledger/README.md, "Side observations").
-- Types and names only, no logic. The store may be absent (no observation; the CI fixture): then no row.
--
-- Columns, from the line's keys: line_id, observation_id, state (to_confirm, confirmed, rejected), at_text (key "at", as
-- written) and at (as a date), by_who (key "by"), cik, rows_text (key "rows"), what, evidence, query, row_count (key "count", the
-- rows the confirming query returned), reason. Added: line_keys (sorted, for the tests), line_in_file, content_hash (sha256 over
-- the fields in the script's order joined by chr 31, a missing field as the empty text; equals line_id unless the line was
-- edited) and seq (the line's place in the recorded hash list, stg_ledger_side_observation_hash: the order of record; null when
-- the line's hash is not recorded).
{%- set store = var('ledger_side_observations_file') -%}
{%- set n_store = 0 -%}
{%- if execute -%}
    {%- set found = run_query("select count(*) from glob('" ~ store ~ "')") -%}
    {%- set n_store = found.columns[0].values()[0] -%}
{%- endif %}
{% if n_store > 0 %}
with raw as (
    select json, row_number() over () as line_in_file
    from read_ndjson_objects('{{ store }}')
)

, typed as (
    select
        json ->> 'line_id' as line_id
        , json ->> 'observation_id' as observation_id
        , json ->> 'state' as state
        , json ->> 'at' as at_text
        , try_cast(json ->> 'at' as date) as at
        , json ->> 'by' as by_who
        , json ->> 'cik' as cik
        , json ->> 'rows' as rows_text
        , json ->> 'what' as what
        , json ->> 'evidence' as evidence
        , json ->> 'query' as query
        , json ->> 'count' as row_count
        , json ->> 'reason' as reason
        , list_sort(json_keys(json)) as line_keys
        , line_in_file
    from raw
)

select
    t.*
    , sha256(
        coalesce(observation_id, '') || chr(31) || coalesce(state, '') || chr(31) || coalesce(at_text, '') || chr(31)
        || coalesce(by_who, '') || chr(31) || coalesce(cik, '') || chr(31) || coalesce(rows_text, '') || chr(31)
        || coalesce(what, '') || chr(31) || coalesce(evidence, '') || chr(31) || coalesce(query, '') || chr(31)
        || coalesce(row_count, '') || chr(31) || coalesce(reason, '')
      ) as content_hash
    , h.seq
from typed t
left join {{ ref('stg_ledger_side_observation_hash') }} h on h.line_id = t.line_id
{% else %}
select
    cast(null as varchar) as line_id, cast(null as varchar) as observation_id, cast(null as varchar) as state
    , cast(null as varchar) as at_text, cast(null as date) as at, cast(null as varchar) as by_who, cast(null as varchar) as cik
    , cast(null as varchar) as rows_text, cast(null as varchar) as what, cast(null as varchar) as evidence
    , cast(null as varchar) as query, cast(null as varchar) as row_count, cast(null as varchar) as reason
    , cast(null as varchar[]) as line_keys, cast(null as bigint) as line_in_file, cast(null as varchar) as content_hash
    , h.seq
from {{ ref('stg_ledger_side_observation_hash') }} h
where false
{% endif %}
