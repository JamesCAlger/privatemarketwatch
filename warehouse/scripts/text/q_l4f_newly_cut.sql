-- Text slice L task L4 fix round 1: the cells the cut reads from the cell alone that the first version (cut only where the label's core
-- equalled the cell) did not cut: instrument_cut = cut and the cell, white space collapsed, is not the label core. One row per
-- distinct cell with the head, the tail, the label core and the number of positions. Read it by eye. Read-only.
select right(n.cik, 4) as fund, n.issuer_text as head, n.instrument_text as tail
    , r.core as label_core, count(*) as positions, min(n.report_date) as first_q
from int_page_name_cell n join int_label_read r using (accession, context_id)
where n.instrument_cut = 'cut'
  and regexp_replace(trim(r.core), '\s+', ' ', 'g') <> n.issuer_text || ' - ' || n.instrument_text
group by all order by 1, 2, 3
