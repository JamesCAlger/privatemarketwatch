-- Totals slice T8 (2026-11-30): the decisions store of the warehouse ledger, one row per line of
-- ledger/decisions/*.jsonl (var ledger_decisions_dir; the CI fixture passes its own folder). Written only by
-- ledger/record_decision.py. Types and names only, no logic. The store may be empty (no file): then no row.
--
-- Columns, from the line's keys: decision_id, finding_id, check, cik, kind, disposition_class (key "class"), fix_ref,
-- decided_by (key "by"), decided_at_text (key "at", as written) and decided_at (as a date, null if not a date), seen (the
-- finding's numbers when decided: the exact text of ledger_finding.seen), evidence, reason. Added: line_keys (the line's
-- keys, sorted: the tests check them), file_name, line_in_file (display only), content_hash (macro
-- ledger_decision_hash, recomputed from the fields; equals decision_id unless the line was edited), seq (the line's
-- place in the recorded hash list, ledger/decision_hashes.txt: the order decisions were recorded; null when the line's
-- hash is not recorded). "Latest" in the ledger means the largest seq.
{%- set pattern = var('ledger_decisions_dir') ~ '/*.jsonl' -%}
{%- set n_files = 0 -%}
{%- if execute -%}
    {%- set found = run_query("select count(*) from glob('" ~ pattern ~ "')") -%}
    {%- set n_files = found.columns[0].values()[0] -%}
{%- endif %}
{% if n_files > 0 %}
with raw as (
    select
        json
        , regexp_replace(filename, '^.*[\\/]', '') as file_name
        , row_number() over (partition by filename) as line_in_file
    from read_ndjson_objects('{{ pattern }}', filename = true)
)

, typed as (
    select
        json ->> 'decision_id' as decision_id
        , json ->> 'finding_id' as finding_id
        , json ->> 'check' as "check"
        , json ->> 'cik' as cik
        , json ->> 'kind' as kind
        , json ->> 'class' as disposition_class
        , json ->> 'fix_ref' as fix_ref
        , json ->> 'by' as decided_by
        , json ->> 'at' as decided_at_text
        , try_cast(json ->> 'at' as date) as decided_at
        , json ->> 'seen' as seen
        , json ->> 'evidence' as evidence
        , json ->> 'reason' as reason
        , list_sort(json_keys(json)) as line_keys
        , file_name
        , line_in_file
    from raw
)

select
    t.*
    , {{ ledger_decision_hash() }} as content_hash
    , h.seq
from typed t
left join {{ ref('stg_ledger_decision_hash') }} h on h.decision_id = t.decision_id
{% else %}
select
    cast(null as varchar) as decision_id, cast(null as varchar) as finding_id, cast(null as varchar) as "check"
    , cast(null as varchar) as cik, cast(null as varchar) as kind, cast(null as varchar) as disposition_class
    , cast(null as varchar) as fix_ref, cast(null as varchar) as decided_by, cast(null as varchar) as decided_at_text
    , cast(null as date) as decided_at, cast(null as varchar) as seen, cast(null as varchar) as evidence
    , cast(null as varchar) as reason, cast(null as varchar[]) as line_keys, cast(null as varchar) as file_name
    , cast(null as bigint) as line_in_file, cast(null as varchar) as content_hash, h.seq
from {{ ref('stg_ledger_decision_hash') }} h
where false
{% endif %}
