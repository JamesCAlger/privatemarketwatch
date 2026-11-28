-- Text slice L task L6: for each proposable unit, each core with the printed issuer and instrument of its positions (the page, read only by this query
-- for the owner and for writing fixtures; the bundle does NOT carry it). Read-only.
select m.unit_key, m.report_date, substr(m.core, 1, 90) as core, substr(c.issuer_text, 1, 60) as page_issuer, substr(c.instrument_text, 1, 40) as page_instrument
from int_text_name_unit_member m
join int_text_name_unit_label u on u.unit_key = m.unit_key and u.proposable
left join int_page_name_cell c on c.accession = m.accession and c.context_id = m.context_id
order by m.unit_key, m.core, m.report_date;
