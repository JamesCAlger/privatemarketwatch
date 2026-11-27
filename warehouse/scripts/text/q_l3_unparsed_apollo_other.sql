-- Text slice L task L3: published Apollo labels no rule fits (outcome unparsed, reason no_fit). Read-only.
select o.report_date || ' | ' || r.label as r
from int_label_outcome o join int_label_read r using (accession, context_id)
where o.is_published and o.cik = '0001837532' and o.unparsed_reason = 'no_fit' order by o.report_date, r.label
