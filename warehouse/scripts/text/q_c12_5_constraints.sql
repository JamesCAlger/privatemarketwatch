-- C12 final counts, table 5: the class constraints K1 to K12 (int_text_class_constraint, read side, all quarters) per constraint, fund
-- and result; listed = rows of an information constraint that carry a reason (they never fail).
select constraint_name, cik, count(*) filter (where result = 'pass') as pass, count(*) filter (where result = 'fail') as fail,
       count(*) filter (where result = 'not_applicable') as not_applicable,
       count(*) filter (where result <> 'fail' and reason is not null and reason <> '' and reason not like 'label_only%') as with_reason
from int_text_class_constraint group by all order by 1, 2
