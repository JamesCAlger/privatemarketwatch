-- Text slice L task L2 fix round 1: published labels unparsed as part_spans_decoration (Apollo) or any reason (Blue Owl), with their core. Read-only.
select right(o.cik, 4) || ' ' || o.report_date || ' ' || o.unparsed_reason || ' | ' || r.label || ' || core: ' || r.core as r
from int_label_outcome o join int_label_read r using (accession, context_id)
where o.is_published and ((o.cik like '%7532' and o.unparsed_reason = 'part_spans_decoration') or (o.cik like '%2554' and o.outcome = 'unparsed'))
order by hash(r.label)
