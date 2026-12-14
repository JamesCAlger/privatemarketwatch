-- Slice 6 S9 (2026-12-15): what the queue shows of each ledger finding besides its state and size, one row per finding_id of every
-- entry of macro ledger_finding_sources, from the entry's optional display keys (macros/ledger.sql): field, reason_or_group, kind.
-- Display only: never part of seen, the id or the size, and ledger_finding is not changed. An entry without a key shows null; the
-- ten sources older than slice 6 have no kind. Read by ledger_queue.
{%- set sources = ledger_finding_sources() %}
{% for s in sources %}
{{ 'union all' if not loop.first }}
select
    '{{ s.check }}:' || finding_id as finding_id
    , '{{ s.check }}' as "check"
    , cast({{ s.get('field', 'null') }} as varchar) as field
    , cast({{ s.get('group', 'null') }} as varchar) as reason_or_group
    , cast({{ s.get('kind', 'null') }} as varchar) as kind
from {{ ref(s.check) }}
{% endfor %}
