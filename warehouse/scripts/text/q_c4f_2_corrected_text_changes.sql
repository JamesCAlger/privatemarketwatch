-- C4 fix round 1: positions read from the corrected instrument text (int_class_corrected_page read_by corrected_text): the read side's
-- value against the corrected entry point's, per fund and field, grouped
select c.cik, c.field, r.value as read_value, r.status as read_status, c.value as corrected_value, c.status as corrected_status
  , c.source as corrected_source, count(*) n
from int_class_corrected_page c
join int_text_class_read r on r.accession = c.accession and r.context_id = c.context_id and r.field = c.field
where c.read_by = 'corrected_text' and r.value is distinct from c.value
group by all order by 1, 2, n desc
