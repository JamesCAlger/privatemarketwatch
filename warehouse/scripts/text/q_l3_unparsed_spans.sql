-- Text slice L task L3: published labels read as part_spans_decoration (a cut crosses a decoration int_label took out). Read-only.
select o.report_date || ' | ' || r.label as r
from int_label_outcome o join int_label_read r using (accession, context_id)
where o.is_published and o.unparsed_reason = 'part_spans_decoration' order by o.report_date, r.label
