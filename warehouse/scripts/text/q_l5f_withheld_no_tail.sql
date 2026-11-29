-- Text slice L task L5 fix round 1 item 1: withheld rows with no cell tail, what the cell prints. Read-only.
select right(w.cik, 4) as fund, w.report_date, substr(c.issuer_text, 1, 60) as page_issuer, c.cut_refusal, substr(w.value, 1, 40) as label_instrument
from int_text_name_withheld w join int_page_name_cell c on c.accession = w.accession and c.context_id = w.context_id
where w.cell_tail is null order by 1, 2, 3 limit 14
