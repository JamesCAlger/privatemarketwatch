-- Text slice L task L5 fix round 1 item 3: the HPS page_longer rows that are not the refused dash cut, with the label as filed. Read-only.
select h.report_date, substr(h.page_value, 1, 60) as page_value, substr(h.value, 1, 60) as label_issuer, substr(l.label, 1, 90) as label_filed
from int_text_name_held h
join int_page_name_cell c on c.accession = h.accession and c.context_id = h.context_id
join int_label l on l.accession = h.accession and l.context_id = h.context_id
where h.part = 'issuer' and h.cik like '%8126' and h.difference_kind = 'page_longer' and c.cut_refusal is null
order by 1, 2 limit 12
