-- Text slice L task L7: example values of the N6 failures with a positive fair value and of every distinct N7 failure text. Read-only.
select constraint_name, right(cik, 4) as fund, value, detail, fair_value_not_positive, count(*) n
from int_text_name_constraint
where result = 'fail' and ((constraint_name like 'N6%' and not fair_value_not_positive) or constraint_name like 'N7%')
group by all order by 1, 2, n desc limit 60;
