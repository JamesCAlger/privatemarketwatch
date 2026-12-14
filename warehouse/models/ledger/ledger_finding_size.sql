-- Slice 6 S8, for the S5 finding models only (2026-12-14; spec 2.6): the size of a finding, one row per finding_id of every entry of
-- macro ledger_finding_sources that declares 'size'. Kept apart from ledger_finding so that ledger_finding's columns, its ids and the
-- older sources stay exactly as they were; join on finding_id. The older finding models have no row list yet and are not here (plan S8).
--
-- positions          distinct positions of the finding's rows
-- latest_report_date the latest report date on which the finding has a row
-- fair_value_latest  fair value of its rows on that date: the sort key of the queue
-- fair_value_all     fair value of its rows summed over every report date
-- Size orders the queue; it is not a measure of error, and it is never part of seen or of the id.
{%- set sources = ledger_finding_sources() | selectattr('size', 'defined') | list %}
{% for s in sources %}
{{ 'union all' if not loop.first }}
select
    '{{ s.check }}:' || finding_id as finding_id
    , '{{ s.check }}' as "check"
    , cik
    , positions
    , latest_report_date
    , fair_value_latest
    , fair_value_all
from {{ ref(s.check) }}
{% endfor %}
