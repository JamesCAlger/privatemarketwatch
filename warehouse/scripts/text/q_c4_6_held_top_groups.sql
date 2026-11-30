-- C4: the three largest groups per constraint (fund, field, published value and rule text, held value and rule text), one example each
with h as (
  select h.*, ra.text_printed as pub_text, ra.source as pub_src, rh.text_printed as held_text
  from int_text_class_held h
  left join int_class_text_rule ra on ra.rule_id = h.rule_id
  left join int_class_text_rule rh on rh.rule_id = h.held_rule_id
), g as (
  select constraint_name, cik, field, coalesce(value, '-') as pub_value, coalesce(pub_src || ':' || pub_text, source) pub, held_value
    , coalesce(held_source || ':' || held_text, held_source) held, count(*) n
    , min(accession || '|' || context_id || '|' || report_date) example
  from h group by all
)
select * from (select *, row_number() over (partition by constraint_name order by n desc, cik) rn from g) where rn <= 3
order by constraint_name, rn
