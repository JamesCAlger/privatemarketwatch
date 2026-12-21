{#- PR 42 review fix 3 (2026-12-18): the conflict of the text corrections (steps text, class and industry), decided in their own models
    (int_correction_name, int_correction_class, int_correction_industry) AFTER the old-value check, not at int_correction_screen. The
    screen cannot see the read these steps compare with (those models read int_row_corrected, which reads the screen), so a stale new
    (warehouse) correction used to count toward a conflict and reject a valid one with it.

    text_correction_conflict_key(step, value, is_withdrawal): the text a correction sets, comparable between corrections of one field
      row. The key the screen used for these steps before fix 3: '<withdrawn>' for a withdrawal; a name or class value with white space
      made one space (footnote marks are NOT stripped: "X" and "X (1)" conflict, conservative); an industry by macro page_heading_key.

    text_correction_conflict(decided, positions): the rows of relation or CTE `decided` (columns accession, context_id, field_row, outcome_key,
      conflict_key) with outcome_key 'rejected|conflict' on every row of a field row (accession, context_id, field_row) where the rows
      NOT rejected expected_value_differs carry more than one distinct conflict_key. `positions` is a relation with accession and
      context_id of the positions after corrections (int_row_corrected; its presence there is the application's own test, so the models
      agree). A conflict on a context that is no position is labelled 'rejected|target_not_position', the label the application gives
      that target (Part 2 Task 3, notes item 7). ONLY a would-be conflict is relabelled: every other row on a non-position keeps the
      outcome its model gave it (owner ruling 2026-12-18: no real row may change label). Since the owner's ruling of 2026-12-21 (Part 2
      account item 9) all three callers label a non-position target rejected|target_not_position themselves, first, so this branch
      changes no row of theirs today; it stays as a guard. A row rejected expected_value_differs keeps that
      outcome and does not count. Every other outcome gives way to the conflict, as when the screen decided it before any of them. -#}
{% macro text_correction_conflict_key(step, value='s.value', is_withdrawal='s.is_withdrawal') -%}
case when {{ is_withdrawal }} then '<withdrawn>'
     else {% if step == 'industry' %}{{ page_heading_key(value) }}{% else %}trim(regexp_replace({{ value }}, '\s+', ' ', 'g')){% endif %}
end
{%- endmacro %}

{% macro text_correction_conflict(decided, positions) -%}
select d.* replace (
    case when d.outcome_key is distinct from 'rejected|expected_value_differs' and x.accession is not null
              then case when p.accession is null then 'rejected|target_not_position' else 'rejected|conflict' end
         else d.outcome_key end as outcome_key
)
from {{ decided }} d
left join (select distinct accession, context_id from {{ positions }}) p
    on p.accession = d.accession and p.context_id = d.context_id
left join (
    select accession, context_id, field_row
    from {{ decided }}
    where outcome_key is distinct from 'rejected|expected_value_differs'
    group by accession, context_id, field_row
    having count(distinct conflict_key) > 1
) x on x.accession = d.accession and x.context_id = d.context_id and x.field_row = d.field_row
{%- endmacro %}
