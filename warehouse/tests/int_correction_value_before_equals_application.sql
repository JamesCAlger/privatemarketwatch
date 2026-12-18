-- Slice 7 task 4 fix round 1. The value a new (warehouse) correction is compared with (int_correction_value_before) is the value
-- int_correction_application reports as value_before, wherever the application decided an applied or a no_op outcome at step filed,
-- converted, reading_input or companion (null read as '(empty)'). A difference means a correction would be compared with another value
-- than the one it replaces. Returns every row that differs.
select a.correction_id, a.accession, a.context_id, a.step, a.outcome, a.reason,
       coalesce(a.value_before, '(empty)') as application_value_before, vb.value_before as value_before_model
from {{ ref('int_correction_application') }} a
left join {{ ref('int_correction_value_before') }} vb
    on vb.correction_id = a.correction_id and vb.accession = a.accession and vb.context_id = a.context_id
where a.outcome in ('applied', 'no_op') and a.step in ('filed', 'converted', 'reading_input', 'companion')
  and a.context_id is not null
  and coalesce(a.value_before, '(empty)') is distinct from vb.value_before
