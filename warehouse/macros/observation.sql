{#- Slice 6 S2 (2026-12-14). The one place that names the fields of the observation tables (int_observation_field,
    int_observation, wh_fact_observation), the model each field is taken from, and the type its value has in the wide
    table. A field is added here and nowhere else; the tests int_observation_field_sources_covered and
    int_observation_matches_field read this list, so a field of a source model that is not listed here fails the build
    instead of being dropped. value_type: num (a double, value_num), date (value_date), text (value), bool (value
    'true' or empty).
    var observation_fields_only (unit tests only, never set in dbt_project.yml): a list of field names; when given, only
    those fields are returned, so a unit test can state a short grid. -#}
{% macro observation_fields() -%}
{%- set only = var('observation_fields_only', none) -%}
{%- set fields = observation_field_list() -%}
{%- if only is none -%}
{{ return(fields) }}
{%- else -%}
{{ return(fields | selectattr('field', 'in', only) | list) }}
{%- endif -%}
{%- endmacro %}

{% macro observation_field_list() -%}
{{ return([
    {'field': 'fair_value', 'source_model': 'int_field_classed', 'value_type': 'num'},
    {'field': 'cost', 'source_model': 'int_field_classed', 'value_type': 'num'},
    {'field': 'principal_amount', 'source_model': 'int_field_classed', 'value_type': 'num'},
    {'field': 'principal_amount_usd', 'source_model': 'int_field_classed', 'value_type': 'num'},
    {'field': 'shares', 'source_model': 'int_field_classed', 'value_type': 'num'},
    {'field': 'pct_of_net_assets', 'source_model': 'int_field_classed', 'value_type': 'num'},
    {'field': 'interest_rate', 'source_model': 'int_field_classed', 'value_type': 'num'},
    {'field': 'interest_rate_cash', 'source_model': 'int_field_classed', 'value_type': 'num'},
    {'field': 'pik_rate', 'source_model': 'int_field_classed', 'value_type': 'num'},
    {'field': 'spread', 'source_model': 'int_field_classed', 'value_type': 'num'},
    {'field': 'maturity_date', 'source_model': 'int_field_classed', 'value_type': 'date'},
    {'field': 'interest_rate_kind', 'source_model': 'int_field_classed', 'value_type': 'text'},
    {'field': 'principal_amount_currency', 'source_model': 'int_field_corrected', 'value_type': 'text'},
    {'field': 'cost_currency', 'source_model': 'int_field_corrected', 'value_type': 'text'},
    {'field': 'principal_fx_rate', 'source_model': 'int_field_corrected', 'value_type': 'num'},
    {'field': 'maturity_precision', 'source_model': 'int_maturity_precision', 'value_type': 'text'},
    {'field': 'issuer', 'source_model': 'int_name_corrected', 'value_type': 'text'},
    {'field': 'instrument_text', 'source_model': 'int_name_corrected', 'value_type': 'text'},
    {'field': 'asset_category', 'source_model': 'int_class_corrected', 'value_type': 'text'},
    {'field': 'lien_position', 'source_model': 'int_class_corrected', 'value_type': 'text'},
    {'field': 'instrument_type', 'source_model': 'int_class_corrected', 'value_type': 'text'},
    {'field': 'asset_class', 'source_model': 'int_class_corrected', 'value_type': 'text'},
    {'field': 'exposure_type', 'source_model': 'int_class_corrected', 'value_type': 'text'},
    {'field': 'index_classification', 'source_model': 'int_class_corrected', 'value_type': 'text'},
    {'field': 'industry_text', 'source_model': 'int_industry_corrected', 'value_type': 'text'},
    {'field': 'industry_filled', 'source_model': 'int_industry_corrected', 'value_type': 'text'},
    {'field': 'gics_sector', 'source_model': 'int_industry_gics', 'value_type': 'text'},
    {'field': 'gics_industry_group', 'source_model': 'int_industry_gics', 'value_type': 'text'},
    {'field': 'gics_sub_industry', 'source_model': 'int_industry_gics', 'value_type': 'text'},
    {'field': 'nonaccrual_status', 'source_model': 'int_position_nonaccrual', 'value_type': 'text'},
    {'field': 'non_qualifying', 'source_model': 'int_position_status', 'value_type': 'bool'},
    {'field': 'commitment_status', 'source_model': 'int_position_commitment_status', 'value_type': 'text'},
]) }}
{%- endmacro %}

{#- The wide column of one field, typed, read from the long table's columns (alias l). -#}
{% macro observation_typed_value(value_type) -%}
{%- if value_type == 'num' -%} l.value_num
{%- elif value_type == 'date' -%} l.value_date
{%- elif value_type == 'bool' -%} (l.value = 'true')
{%- else -%} l.value
{%- endif -%}
{%- endmacro %}

{#- The SQL type of a wide column. -#}
{% macro observation_sql_type(value_type) -%}
{%- if value_type == 'num' -%} double
{%- elif value_type == 'date' -%} date
{%- elif value_type == 'bool' -%} boolean
{%- else -%} varchar
{%- endif -%}
{%- endmacro %}
