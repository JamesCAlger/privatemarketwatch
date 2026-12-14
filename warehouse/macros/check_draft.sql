-- Slice 6 S6 (2026-12-14; plan S6, owner checkpoint 2): the design checks and sanity bounds, built as DRAFT finding models.
-- The owner sees their counts before they enter the ledger, so none of them is in macro ledger_finding_sources yet. Their finding
-- models are named int_<check>_finding_draft, not *_finding: the ledger's structural test (tests/ledger_finding_models_listed.sql,
-- pytest test_every_finding_model_file_is_listed) requires every *_finding model to be listed. Entering the ledger is then: rename
-- the model to int_<check>_finding and add one entry to ledger_finding_sources (seen as proposed in docs/s6_checks_built.md).
--
-- One entry per check, in ONE place:
--   check       the check id (seed check_group.check_id); the detail model is int_<check>_detail, the finding int_<check>_finding_draft
--   keys        the detail columns a finding is grouped by, besides cik (always the first key); every key enters the finding id
--   fund_level  true where the check is about a fund and date, not a position: the finding sums the detail's positions column
--               (the detail writes the fund-date's size once), not distinct positions
-- tests/check_draft_findings_cover_detail.sql reads this list.
{% macro check_draft_sources() %}
{{ return([
  {'check': 'rate_bound', 'keys': ['field', 'group_id'], 'fund_level': false},
  {'check': 'page_tag_differs', 'keys': ['field', 'group_id'], 'fund_level': false},
  {'check': 'concept_set_changed', 'keys': ['report_date', 'group_id'], 'fund_level': true},
  {'check': 'rate_legs', 'keys': ['group_id'], 'fund_level': false},
  {'check': 'negative_value', 'keys': ['group_id'], 'fund_level': false},
  {'check': 'value_ratio', 'keys': ['group_id'], 'fund_level': false},
  {'check': 'foreign_unit', 'keys': ['field', 'group_id'], 'fund_level': false},
  {'check': 'equity_shares', 'keys': ['report_date', 'group_id'], 'fund_level': true},
  {'check': 'past_maturity_accruing', 'keys': ['group_id'], 'fund_level': false},
]) }}
{% endmacro %}


-- The entry of one check.
{% macro check_draft_entry(check) -%}
{%- set found = check_draft_sources() | selectattr('check', 'equalto', check) | list -%}
{%- if found | length != 1 -%}{{ exceptions.raise_compiler_error('check_draft_entry: no single entry for ' ~ check) }}{%- endif -%}
{{ return(found[0]) }}
{%- endmacro %}


-- The draft finding of one check over its detail model: one row per cik and keys.
--   finding_id          the first 16 hex characters of md5(check | cik | each key as text). No accession, row number or count enters
--                       it; a date key enters as YYYY-MM-DD (a DATE cast to text).
--   group_version, group_kind  seed check_group (the suggested kind)
--   positions           distinct positions of the detail rows (fund_level: the sum of the detail's positions column)
--   first_report_date, latest_report_date  the first and latest report date with a detail row
--   fair_value_latest   fair value of the detail rows on latest_report_date; fair_value_all summed over every date. Size orders the
--                       queue; it is not a measure of error and would never be part of seen or of the id.
--   example             the detail's example text on its latest row
-- detail: the check's detail model, passed as ref('int_<check>_detail') by the caller so that the model's own text names what it reads.
{% macro check_draft_finding(check, detail) -%}
{%- set e = check_draft_entry(check) -%}
{%- set keys = e['keys'] -%}
with d as (
    select * from {{ detail }}
)

, grp as (
    select group_id, cast(version as varchar) as version, kind from {{ ref('check_group') }} where check_id = '{{ check }}'
)

, latest as (
    select cik{% for k in keys %}, {{ k }}{% endfor %}, max(report_date) as latest_report_date
    from d
    group by all
)

select
    left(md5('{{ check }}|' || d.cik{% for k in keys %} || '|' || coalesce(cast(d.{{ k }} as varchar), ''){% endfor %}), 16) as finding_id
    , d.cik
    {%- for k in keys %}
    , d.{{ k }}
    {%- endfor %}
    , any_value(g.version) as group_version
    , any_value(g.kind) as group_kind
    {%- if e['fund_level'] %}
    , coalesce(sum(d.positions), 0) as positions
    {%- else %}
    , count(distinct d.accession || '|' || d.context_id) as positions
    {%- endif %}
    , min(d.report_date) as first_report_date
    , any_value(l.latest_report_date) as latest_report_date
    , coalesce(sum(d.fair_value) filter (where d.report_date = l.latest_report_date), 0) as fair_value_latest
    , coalesce(sum(d.fair_value), 0) as fair_value_all
    , max_by(d.example, cast(d.report_date as varchar) || '|' || coalesce(d.accession, '') || '|' || coalesce(d.context_id, '')) as example
from d
join latest l on l.cik = d.cik{% for k in keys %} and l.{{ k }} is not distinct from d.{{ k }}{% endfor %}
left join grp g on g.group_id = d.group_id
group by d.cik{% for k in keys %}, d.{{ k }}{% endfor %}
{%- endmacro %}


-- The legs check (spec section 7) on any relation in the long shape (accession, context_id, cik, report_date, field, a value column):
-- where the all-in rate, the cash leg and the PIK rate all hold a value, the cash leg plus the PIK rate must equal the all-in rate
-- within var rate_legs_tolerance. One row per failing position. Used by int_rate_legs_check (int_field_normalised, status normalised)
-- and int_rate_legs_detail (int_observation_field, the final values), so the two cannot drift apart.
{% macro rate_legs_failures(relation, value_col, has_value) -%}
with leg as (
    select
        accession
        , context_id
        , any_value(cik) as cik
        , any_value(report_date) as report_date
        , any_value({{ value_col }}) filter (where field = 'interest_rate' and {{ has_value }}) as all_in
        , any_value({{ value_col }}) filter (where field = 'interest_rate_cash' and {{ has_value }}) as cash
        , any_value({{ value_col }}) filter (where field = 'pik_rate' and {{ has_value }}) as pik
    from {{ relation }}
    where field in ('interest_rate', 'interest_rate_cash', 'pik_rate')
    group by 1, 2
)

select accession, context_id, cik, report_date, all_in, cash, pik, cash + pik - all_in as difference
from leg
where all_in is not null and cash is not null and pik is not null
  and abs(cash + pik - all_in) > {{ var('rate_legs_tolerance') }}
{%- endmacro %}
