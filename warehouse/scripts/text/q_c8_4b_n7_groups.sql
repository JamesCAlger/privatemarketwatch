with o as (select accession, context_id, cik, result, value instr from int_text_name_constraint where constraint_name='N7_equity_instrument_no_spread'),
c as (select accession, context_id, any_value(category) category, any_value(category_source) src, any_value(facts_present) facts,
        bool_or(result='fail' and constraint_name in ('K2','K4')) kfail from int_text_class_constraint group by 1,2)
select o.cik,
  case when o.result='fail' and c.kfail then 'both' when o.result='fail' then 'only_old_N7' when c.kfail then 'only_new_K2K4' end grp,
  c.category, c.facts, count(*) n, min(o.instr) example_instr
from o join c using (accession, context_id)
where o.result='fail' or c.kfail
group by all order by 1,2,5 desc
