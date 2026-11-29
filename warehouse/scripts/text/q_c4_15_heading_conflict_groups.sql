-- C4: heading_conflict held rows grouped by fund, field, nearest heading (published) and farther heading (held)
select h.cik, h.field, h.value, ra.text_printed as nearest_heading, h.held_value, rh.text_printed as farther_heading, count(*) n
  , min(h.accession || '|' || h.context_id) example
from int_text_class_held h
left join int_text_class_read r on r.accession = h.accession and r.context_id = h.context_id and r.field = h.field
left join int_class_text_rule ra on ra.rule_id = r.heading_rule_id
left join int_class_text_rule rh on rh.rule_id = h.held_rule_id
where h.constraint_name = 'heading_conflict'
group by all order by n desc
