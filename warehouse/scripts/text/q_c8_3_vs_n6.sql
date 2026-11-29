with o as (select accession, context_id, cik, result from int_text_name_constraint where constraint_name='N6_debt_instrument_facts'),
n as (select accession, context_id, bool_or(result='fail') k from int_text_class_constraint where constraint_name='K1' group by 1,2),
j as (select o.cik, o.result n6, coalesce(n.k,false) k1fail, n.k is not null k1_present from o left join n using (accession, context_id))
select cik, count(*) filter (where n6='fail') n6_fail, count(*) filter (where k1fail) k1_fail,
 count(*) filter (where n6='fail' and k1fail) both_fail,
 count(*) filter (where n6='fail' and not k1fail) only_old,
 count(*) filter (where n6<>'fail' and k1fail) only_new,
 count(*) filter (where n6<>'not_applicable') n6_evaluated,
 count(*) filter (where k1_present) positions
from j group by 1 order by 1
