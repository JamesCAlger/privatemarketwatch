{#- Owner ruling 2026-12-16 (commitment lines are positions). The one condition under which a "debt carries debt terms"
failure (K1, N6) passes as a commitment line. All four must hold:
  applies                  the constraint is one this rule covers (K1: kind require; N6: always)
  result = 'fail'          the constraint failed on its own rule
  fair_value_not_positive  the row's fair value is at or below zero
  commitment_key not null  the filing marks the row as a commitment line (a left join to int_commitment_line)
A failing row with a fair value above zero, or with no mark, still fails. Cases: tests/commitment_line_cases.sql. -#}
{% macro commitment_line_passes(applies, result, fair_value_not_positive, commitment_key) -%}
(coalesce({{ applies }}, false) and {{ result }} = 'fail' and coalesce({{ fair_value_not_positive }}, false)
 and {{ commitment_key }} is not null)
{%- endmacro %}
