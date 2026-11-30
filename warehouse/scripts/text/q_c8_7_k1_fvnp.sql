select cik, reason, fair_value_not_positive fvnp, count(*) n, count(*) filter (where report_date = (select max(report_date) from int_text_class_constraint x where x.cik=k.cik and x.constraint_name='K1')) latest_quarter
from int_text_class_constraint k where constraint_name='K1' and result='fail' group by all order by 1,2,3
