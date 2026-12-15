-- Slice 6 S8 (2026-12-14 for the S5 finding models; 2026-12-15 for every source; spec 2.6): the size of a finding, one row per
-- finding_id of every entry of macro ledger_finding_sources. Kept apart from ledger_finding so that ledger_finding's columns, its ids
-- and the older sources stay exactly as they were; join on finding_id.
--   An entry with 'size': true carries its size in the finding model itself (the slice 6 sources).
--   An entry with 'size_model' (the ten sources older than slice 6) takes it from that model (int_finding_size_older), which reads
--   the older finding models and their row lists and changes none of them.
--
-- positions          distinct positions of the finding's rows (null where the finding has no positions: a printed total row, an
--                    undescribed layout)
-- latest_report_date the latest report date on which the finding has a row
-- fair_value_latest  fair value of its rows on that date, or the size of the gap or of the totals it targeted (size_basis): the sort
--                    key of the queue
-- fair_value_all     the same summed over every report date
-- size_basis         rows, gap, printed_total or largest_unchecked_total; none for an entry that declares it (the side observations,
--                    slice 6 S10c: an unconfirmed observation has no reliable row count, size_null_reason 'not confirmed')
-- size_null_reason   why there is no size, where there is none
-- Size orders the queue; it is not a measure of error, and it is never part of seen or of the id.
-- tests/ledger_finding_size_one_per_finding.sql: every ledger finding has exactly one row here.
{%- set sources = ledger_finding_sources() %}
{%- set ns = namespace(first=true) %}
{% for s in sources %}
{%- if s.get('size') %}
{{ '' if ns.first else 'union all' }}
select
    '{{ s.check }}:' || finding_id as finding_id
    , '{{ s.check }}' as "check"
    , cik
    , positions
    , latest_report_date
    , fair_value_latest
    , fair_value_all
    , '{{ s.get('size_basis', 'rows') }}' as size_basis
    , {{ "'" ~ s.size_null_reason ~ "'" if s.get('size_null_reason') else 'cast(null as varchar)' }} as size_null_reason
from {{ ref(s.check) }}
{%- set ns.first = false %}
{%- elif s.get('size_model') %}
{{ '' if ns.first else 'union all' }}
select
    '{{ s.check }}:' || finding_id as finding_id
    , '{{ s.check }}' as "check"
    , cik
    , positions
    , latest_report_date
    , fair_value_latest
    , fair_value_all
    , size_basis
    , size_null_reason
from {{ ref(s.size_model) }}
where "check" = '{{ s.check }}'
{%- set ns.first = false %}
{%- endif %}
{% endfor %}
