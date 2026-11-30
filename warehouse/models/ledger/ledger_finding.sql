-- Totals slice T8 (2026-11-30): every finding of every finding model, in one place. One row per finding_id.
-- The models are listed once, in macro ledger_finding_sources (macros/ledger.sql); adding a finding model is one entry
-- there. tests/ledger_finding_models_listed.sql fails when a model named *_finding is missing from that list.
--
-- finding_id         check || ':' || the model's own stable id. The model's id is a hash of stable parts only (each
--                    model's header says which); the prefix keeps two models' ids apart (unique test, error).
-- source_finding_id  the model's own id
-- check              the model's name
-- cik                the fund
-- report_date        the finding's period; null where a finding spans periods (text findings, layout findings)
-- summary            a short text a person reads; never compared
-- seen               the numbers that define the finding, a JSON object with sorted keys and text values (numbers as
--                    exact decimal text, macro ledger_num). A decision stores this text; when the finding's seen text
--                    changes, a disposition no longer applies (ledger_state: reopened). For a block: filed_value,
--                    our_sum, difference (and blocks, first and last report_date, constant for a one-block finding). For
--                    a layout finding: blocks and the period range. For a printed total row: printed fair value and rows.
--                    For a text finding (a group of positions under one fund, constraint and rule pair): positions and
--                    the example (the values that disagree on the group's first position).
{%- set sources = ledger_finding_sources() %}
{% for s in sources %}
{{ 'union all' if not loop.first }}
select
    '{{ s.check }}:' || finding_id as finding_id
    , finding_id as source_finding_id
    , '{{ s.check }}' as "check"
    , cik
    , cast({{ s.report_date }} as date) as report_date
    , left({{ s.summary }}, 240) as summary
    , cast({{ ledger_seen(s) }} as varchar) as seen
from {{ ref(s.check) }}
{% endfor %}
