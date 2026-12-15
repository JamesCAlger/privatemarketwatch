-- Slice 6 S9 (2026-12-15): what the queue shows of each ledger finding besides its state and size, one row per finding_id of every
-- entry of macro ledger_finding_sources, from the entry's optional display keys (macros/ledger.sql): field, reason_or_group, kind.
-- Display only: never part of seen, the id or the size, and ledger_finding is not changed. An entry without a key shows null.
-- Slice 6 close (2026-12-15, owner): the ten sources older than slice 6 (entry key kind_seed) take their kind from seed
-- finding_kind_older by check and group; a group the seed does not list has no kind and the queue test fails. Read by ledger_queue.
{%- set sources = ledger_finding_sources() %}
{% for s in sources %}
{{ 'union all' if not loop.first }}
select
    '{{ s.check }}:' || f.finding_id as finding_id
    , '{{ s.check }}' as "check"
    , cast({{ s.get('field', 'null') }} as varchar) as field
    , cast({{ s.get('group', 'null') }} as varchar) as reason_or_group
{%- if s.get('kind_seed') %}
    , (select max(k.kind) from {{ ref('finding_kind_older') }} k
       where k.check_id = '{{ s.check }}' and k.group_id = cast({{ s.get('group', 'null') }} as varchar)) as kind
{%- else %}
    , cast({{ s.get('kind', 'null') }} as varchar) as kind
{%- endif %}
from {{ ref(s.check) }} f
{% endfor %}
