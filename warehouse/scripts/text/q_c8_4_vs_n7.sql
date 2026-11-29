with o as (select accession, context_id, cik, result from int_text_name_constraint where constraint_name='N7_equity_instrument_no_spread'),
n as (select accession, context_id, bool_or(result='fail' and constraint_name='K2') k2, bool_or(result='fail' and constraint_name='K4') k4, bool_or(result='fail') kany from int_text_class_constraint where constraint_name in ('K2','K4') group by 1,2),
j as (select o.cik, o.result n7, coalesce(n.k2,false) k2, coalesce(n.k4,false) k4 from o left join n using (accession, context_id))
select cik, count(*) filter (where n7='fail') n7_fail, count(*) filter (where k2) k2_fail, count(*) filter (where k4) k4_fail,
 count(*) filter (where n7='fail' and k2) both_k2, count(*) filter (where n7='fail' and k4) both_k4,
 count(*) filter (where n7='fail' and not k2) only_old_vs_k2, count(*) filter (where n7<>'fail' and k2) only_new_k2,
 count(*) filter (where n7<>'not_applicable') n7_evaluated
from j group by 1 order by 1
