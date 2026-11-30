-- C4: lien_without_debt held rows by fund, published category, heading that gave the category and the held lien's heading
select h.cik, r.published_category, rc.text_printed as category_text, h.held_value, rh.text_printed as lien_text, count(*) n
  , min(h.accession || '|' || h.context_id) example
from int_text_class_held h
join int_text_class_read r on r.accession = h.accession and r.context_id = h.context_id and r.field = 'category'
left join int_class_text_rule rc on rc.rule_id = r.rule_id
left join int_class_text_rule rh on rh.rule_id = h.held_rule_id
where h.constraint_name = 'lien_without_debt'
group by all order by n desc
