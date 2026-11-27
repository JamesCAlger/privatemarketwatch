-- Text slice L task L3: every published unparsed label, one per line: fund, quarter, reason, label, core. Read-only.
select right(o.cik, 4) || ' ' || o.report_date || ' ' || o.unparsed_reason || ' | ' || r.label || ' || core: ' || r.core as r
from int_label_outcome o join int_label_read r using (accession, context_id)
where o.is_published and o.outcome = 'unparsed' and o.cik not like '%7532'
order by o.cik, o.report_date, r.label
