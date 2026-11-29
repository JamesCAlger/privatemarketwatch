-- Text slice L task L3: published Apollo labels the head cut left unparsed, with the headings above them. Read-only.
select o.report_date || ' | ' || r.head || ' || h1=' || coalesce((select trim(text) from int_position_heading h where h.accession=o.accession and h.context_id=o.context_id and heading_level=1),'-') || ' || h0=' || coalesce((select trim(text) from int_position_heading h where h.accession=o.accession and h.context_id=o.context_id and heading_level=0),'-') as r
from int_label_outcome o join int_label_read r using (accession, context_id)
where o.is_published and o.unparsed_reason = 'head_not_cut' order by random()
