-- Text slice L task L4: every position with no page issuer, with the reason. Read-only.
select right(n.cik, 4) as fund, n.report_date, n.issuer_reason, n.table_signature is null as no_signature, n.row_index, l.label
from int_page_name_cell n left join int_label l using (accession, context_id)
where n.issuer_text is null order by 1, 2, 3, 5
