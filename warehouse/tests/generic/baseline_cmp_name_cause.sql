{#- Baseline (text slice L task L9): the rows of cmp_name with one cause on one field, or (argument result) with one result that
    has no cause. One test per field and cause, so a rise in one cannot hide behind a fall in another. The ceiling is
    var('cmp_name_max')[field][cause]; for a result without a cause (empty_in_production) it is
    var('cmp_name_max')[field][result]. The ceilings are totals over the funds (no fund is named in a model or a test). -#}
{% test baseline_cmp_name_cause(model, field, cause=none, result=none) %}
{%- set key = cause if cause is not none else result -%}
{{ config(severity='error', warn_if='>0', error_if='>' ~ var('cmp_name_max')[field][key]) }}
select cik, report_date, accession, context_id, field, result, cause, old_wrong_pattern, value_new, value_production,
    value_read, source_read, page_value, label_value, tests_matched
from {{ model }}
where field = '{{ field }}'
{%- if cause is not none %}
  and cause = '{{ cause }}'
{%- else %}
  and result = '{{ result }}'
{%- endif %}
{% endtest %}
