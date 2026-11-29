select constraint_name, result, count(*) as n from int_text_name_constraint group by 1, 2 order by 1, 2
