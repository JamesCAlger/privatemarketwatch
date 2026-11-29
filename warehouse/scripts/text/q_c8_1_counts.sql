select cik, constraint_name, result, coalesce(reason,'-') reason, count(*) n
from int_text_class_constraint
where result = 'fail' or reason is not null
group by 1,2,3,4 order by 1,2,3,4
