{#
  Totals slice T2 (T1 review minor 1): true when a filed axis QName carries one of the standard prefixes the seed
  aggregate_axis intends, us-gaap or us-gaap-supplement (filers use both for the same axis). A filer-extension axis
  with the same local name (for example x:<a seed axis>) does not qualify. The axis column holds the QName as filed
  (stg_filed_context_member.axis); there is no axis namespace column, so the prefix is read. Measured 2026-11-30 on
  the five funds: no rule 10 context had an axis of a seed local name under another prefix (no context moved).
  Used by int_role_structure (rule 10) and int_aggregate.
#}
{% macro aggregate_axis_standard_prefix(axis) %}
    (regexp_replace({{ axis }}, ':.*$', '') in ('us-gaap', 'us-gaap-supplement'))
{% endmacro %}
