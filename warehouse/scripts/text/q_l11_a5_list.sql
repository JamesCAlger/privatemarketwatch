-- L11 A5: the BCRED positions at 2022-09-30 whose page issuer and label issuer differ (kind different): page issuer, label issuer, page row, placement
select r.accession, r.context_id, r.value as page_issuer, r.other_value as label_issuer, c.table_index, c.row_index, c.issuer_row, c.issuer_origin,
       pp.placement_status, pp.row_index as pos_row
from int_text_name_read r
join int_page_name_cell c on c.accession = r.accession and c.context_id = r.context_id
join int_page_position pp on pp.accession = r.accession and pp.context_id = r.context_id
where r.part = 'issuer' and r.status = 'differ' and r.difference_kind = 'different' and c.cik = '0001803498' and c.report_date = date '2022-09-30'
order by c.table_index, c.row_index
