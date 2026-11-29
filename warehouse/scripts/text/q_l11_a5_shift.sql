-- L11 A5: positions whose label issuer equals the PAGE issuer of another published position of the same filing and table (a label that names a neighbour), by fund and quarter
with d as (
    select r.accession, r.context_id, r.cik, r.report_date, r.value as page_issuer, r.other_value as label_issuer, c.table_index, c.row_index
    from int_text_name_read r join int_page_name_cell c on c.accession = r.accession and c.context_id = r.context_id
    where r.part = 'issuer' and r.status = 'differ' and r.difference_kind = 'different'
), p as (
    select r.accession, c.table_index, c.row_index, r.value as page_issuer
    from int_text_name_read r join int_page_name_cell c on c.accession = r.accession and c.context_id = r.context_id where r.part = 'issuer'
)
select d.cik, d.report_date, count(*) as different_rows, count(*) filter (where exists (
    select 1 from p where p.accession = d.accession and p.table_index = d.table_index and p.row_index <> d.row_index and p.page_issuer = d.label_issuer and abs(p.row_index - d.row_index) <= 3)) as label_names_a_neighbour
from d group by 1, 2 having label_names_a_neighbour > 0 order by 1, 2
