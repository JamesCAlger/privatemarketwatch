select cik, constraint_name, count(*) filter (where result='pass') pass, count(*) filter (where result='fail') fail, count(*) filter (where result='not_applicable') na, count(*) filter (where result='not_applicable' and reason='no_category') nocat
from int_text_class_constraint group by 1,2 order by 2,1
