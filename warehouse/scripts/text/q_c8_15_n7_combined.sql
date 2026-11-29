with o as (select accession, context_id, cik, result from int_text_name_constraint where constraint_name='N7_equity_instrument_no_spread'),
c as (select accession, context_id, bool_or(result='fail') kfail from int_text_class_constraint where constraint_name in ('K2','K4') group by 1,2)
select o.cik, count(*) filter (where o.result='fail') n7_fail, count(*) filter (where c.kfail) k2k4_fail,
 count(*) filter (where o.result='fail' and c.kfail) as both_fail, count(*) filter (where o.result='fail' and not c.kfail) as only_n7, count(*) filter (where o.result<>'fail' and c.kfail) as only_k
from o join c using (accession, context_id) group by 1 order by 1
