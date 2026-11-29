-- L11: held rows and findings by fund and constraint
select h.cik, h.constraint_name, count(*) as held_rows, count(distinct h.difference_kind) as kinds, count(*) filter (where h.difference_kind = 'different') as different, count(*) filter (where h.difference_kind = 'punctuation_only') as punct
from int_text_name_held h group by 1, 2 order by 2, 1
