{#- Baseline (text slice C task C11): the rows of cmp_class per fund, field and cause (or, for the rows that are not compared, the result
    not_in_production), against the number recorded in var('cmp_class_max')[fund][field][key]. The var holds an entry for every fund, field
    and cause of the closed list plus not_in_production, zero included, so a fund or cause missing from it is a failure, not a pass
    (pytest test_cmp_class.py checks the var against the closed list).
    direction=above: every key whose actual count is HIGHER than the recorded number (or has no record).
    direction=moved: every key whose actual count differs from the recorded number in either direction, so a fall is seen too and the
    recorded number is lowered with a reason.
    Fix round 1 (ruling 40): above is an error, moved a warning, as for cmp_name. The fund key is in dbt_project.yml only;
    no model or test SQL names a fund. -#}
{% test baseline_cmp_class_cause(model, direction) %}
{%- if direction == 'above' -%}
{{ config(severity='error', error_if='>0', warn_if='>0') }}
{%- else -%}
{{ config(severity='warn', warn_if='>0') }}
{%- endif %}
with recorded(cik, field, key, recorded_count) as (
    values
    {%- set ns = namespace(first=true) -%}
    {%- for cik, fields in var('cmp_class_max').items() -%}
    {%- for field, keys in fields.items() -%}
    {%- for key, n in keys.items() %}
    {{ '' if ns.first else ', ' }}('{{ cik }}', '{{ field }}', '{{ key }}', {{ n }}){%- set ns.first = false -%}
    {%- endfor -%}
    {%- endfor -%}
    {%- endfor %}
)

, actual as (
    select cik, field, coalesce(cause, result) as key, count(*) as actual_count
    from {{ model }}
    where cause is not null or result = 'not_in_production'
    group by 1, 2, 3
)

select
    coalesce(r.cik, a.cik) as cik
    , coalesce(r.field, a.field) as field
    , coalesce(r.key, a.key) as key
    , r.recorded_count
    , coalesce(a.actual_count, 0) as actual_count
from recorded r
full join actual a on a.cik = r.cik and a.field = r.field and a.key = r.key
where {% if direction == 'above' -%}
    coalesce(a.actual_count, 0) > coalesce(r.recorded_count, 0)
{%- else -%}
    coalesce(a.actual_count, 0) <> coalesce(r.recorded_count, -1)
{%- endif %}
{% endtest %}
