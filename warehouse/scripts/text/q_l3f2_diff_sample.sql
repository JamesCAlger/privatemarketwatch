-- Text slice L task L3 fix round 2: Apollo issuer differences of kind different (all quarters), a sample with the label, the
-- label issuer part and headings. Read-only.
select h.report_date, substr(h.page_value, 1, 50) as page_issuer, substr(h.value, 1, 50) as label_value, substr(l.label, 1, 90) as label
    , (select trim(text) from int_position_heading g where g.accession = h.accession and g.context_id = h.context_id and heading_level = 1) as h1
    , (select trim(text) from int_position_heading g where g.accession = h.accession and g.context_id = h.context_id and heading_level = 0) as h0
from int_text_name_held h join int_label l using (accession, context_id)
where h.part = 'issuer' and h.difference_kind = 'different' and h.cik = '0001837532'
order by random() limit 25
