-- L11 part B: the Apollo positions placed after corrections whose own issuer cell is blank (issuer carried from the row above), with the
-- carried issuer and the label core beside it (a consistency check only: is the carried issuer inside the label?).
select p.report_date, p.row_index, p.issuer_row, p.issuer_text as carried_issuer, p.instrument_text
    , contains(r.core, p.issuer_text) as label_holds_issuer, left(r.core, 110) as label_core
from int_name_corrected_page_cell p
left join int_label_read r on r.accession = p.accession and r.context_id = p.context_id
where p.cik = '0001837532' and p.issuer_origin = 'carried'
order by p.report_date, p.row_index
