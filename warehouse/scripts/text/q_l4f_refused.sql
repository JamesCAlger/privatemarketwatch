-- Text slice L task L4 fix round 1: the refused cuts with their held tail (cell_instrument_tail) and reason, per distinct cell. Read-only.
select right(cik, 4) as fund, cut_refusal, issuer_text as whole_cell, cell_instrument_tail as held_tail, count(*) as positions
from int_page_name_cell where instrument_cut = 'refused' group by all order by 1, 2, 3
