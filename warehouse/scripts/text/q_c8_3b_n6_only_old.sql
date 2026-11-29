select o.cik, o.reason, c.category, c.category_source, c.family, c.facts_present, o.fair_value_not_positive fvnp, count(*) n, min(o.value) instr, min(o.accession||'|'||o.context_id) ex
from int_text_name_constraint o
join (select accession, context_id, any_value(category) category, any_value(category_source) category_source, any_value(family) as family, any_value(facts_present) facts_present from int_text_class_constraint group by 1,2) c using (accession, context_id)
where o.constraint_name='N6_debt_instrument_facts' and o.result='fail'
 and not exists (select 1 from int_text_class_constraint k where k.accession=o.accession and k.context_id=o.context_id and k.constraint_name='K1' and k.result='fail')
group by all
