-- C11: the not_yet_explained rows against every constraint int_text_class_held holds on the position and deciding read field, and the label's
-- value of that field (int_text_class_read.label_value): is a group of them production following the label?
select c.cik, c.field, c.value_here, c.value_production, c.deciding_field, h.constraint_name, h.held_value, h.held_source, r.label_value,
    count(*) n
from cmp_class c
left join int_text_class_held h on h.accession = c.accession and h.context_id = c.context_id and h.field = c.deciding_field
left join int_text_class_read r on r.accession = c.accession and r.context_id = c.context_id and r.field = c.deciding_field
where c.cause = 'not_yet_explained'
group by all
order by n desc
