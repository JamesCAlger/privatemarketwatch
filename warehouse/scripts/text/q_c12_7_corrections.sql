-- C12 final counts, table 7: the class corrections (int_correction_class) by field, outcome and basis.
select field, outcome_key, coalesce(class_basis, '(none)') as class_basis, count(*) as corrections
from int_correction_class group by all order by 1, 2, 3
