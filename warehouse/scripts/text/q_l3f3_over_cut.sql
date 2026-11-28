-- Text slice L task L3 fix round 3: published positions whose label was cut at the brand heading although the brand begins the printed
-- legal name (the rows of tests/baseline_int_label_head_cut_over_cut.sql), with the word that follows the brand. The page is read here for
-- the records only. Read-only.
select o.report_date || ' | brand ' || h.text || ' | label issuer ' || i.text || ' | printed ' || c.issuer_text as r
from int_label_outcome o
join int_label_part h on h.accession = o.accession and h.context_id = o.context_id and h.part = 'heading_text' and h.level = 0
join int_label_part i on i.accession = o.accession and i.context_id = o.context_id and i.part = 'issuer'
join int_page_name_cell c on c.accession = o.accession and c.context_id = o.context_id
where o.is_published and lower(replace(c.issuer_text, ' ', '')) = lower(replace(h.text || i.text, ' ', ''))
order by 1
