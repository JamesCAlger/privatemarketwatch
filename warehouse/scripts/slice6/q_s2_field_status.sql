-- Slice 6 S2: rows of int_observation_field per field and status (with the source model and the status class), and how many hold a
-- value, a rule id, a correction id and a grade. Read-only.
select field, source_model, coalesce(status, '(none)') as status, status_class, count(*) as n, count(value) as with_value,
    count(rule_id) as with_rule, count(correction_id) as with_correction, count(grade) as with_grade
from int_observation_field
group by all
order by source_model, field, status
