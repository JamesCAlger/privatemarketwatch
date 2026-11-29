-- Text slice C task C4: every published class value carries the rule that gave it (rule_id) and a grade, or comes from the row's cash flag
-- (source role, category cash). Ceiling 0, error. Read side and after-corrections entry point.
with v as (
    select accession, context_id, field, value, source, rule_id, grade, 'read' as basis from {{ ref('int_text_class_read') }}
    union all
    select accession, context_id, field, value, source, rule_id, grade, 'corrected_page' from {{ ref('int_class_corrected_page') }}
)
select * from v
where value is not null
  and (grade is null
       or (rule_id is null and not (source = 'role' and field = 'category' and value = 'cash')))
