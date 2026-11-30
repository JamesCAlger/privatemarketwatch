-- C11 fix round 1: the lien_position result in cmp_class of the 9 positions whose other_secured heading is held behind a nearer unsecured heading
select c.result, c.value_here, c.value_production, count(*) n
from int_text_class_held h join cmp_class c on c.accession = h.accession and c.context_id = h.context_id and c.field = 'lien_position'
where h.held_value = 'other_secured' group by all
