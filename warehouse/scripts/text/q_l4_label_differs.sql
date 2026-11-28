-- Text slice L task L4: positions of a rule with a cut where the issuer cell does not equal the label's core (instrument_cut
-- label_differs): the list for task L6. Per fund the count, how many hold the separator, and examples. Read-only.
select right(n.cik, 4) as fund, n.report_date, n.issuer_text as cell, r.core as label_core, n.cell_has_separator as sep
from int_page_name_cell n join int_label_read r using (accession, context_id)
where n.instrument_cut = 'label_differs'
order by n.cik, n.cell_has_separator desc, n.report_date
