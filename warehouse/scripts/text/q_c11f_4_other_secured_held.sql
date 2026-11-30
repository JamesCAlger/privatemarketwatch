-- part 2 (run as q_c11f_4): positions where other_secured is held, not published (a nearer heading states another lien)
select h.constraint_name, h.field, h.value as published_value, h.held_value, count(distinct h.accession || h.context_id) positions
from int_text_class_held h where h.held_value = 'other_secured' or (h.value = 'other_secured' and h.field = 'lien')
group by all order by positions desc
