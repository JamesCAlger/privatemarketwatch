-- L11 A5: the 19 positions with the printed row they sit in: row index, the printed issuer cell and the next cell, and the label of the position (as filed)
select c.row_index as printed_row, c.table_index, r.value as page_issuer, r.other_value as label_issuer,
       list_slice(dr.cells, 1, 2) as first_cells
from int_text_name_read r
join int_page_name_cell c on c.accession = r.accession and c.context_id = r.context_id
join stg_filed_document_row dr on dr.accession = c.accession and dr.row_index = c.row_index
where r.part = 'issuer' and r.status = 'differ' and r.difference_kind = 'different' and c.cik = '0001803498' and c.report_date = date '2022-09-30'
order by c.table_index, c.row_index
