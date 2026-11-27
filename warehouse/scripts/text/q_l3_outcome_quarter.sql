-- Text slice L task L3: outcomes per fund and quarter, published positions. Read-only.
select right(cik, 4) || ' ' || report_date || ' split ' || count(*) filter (where outcome = 'split') || ' issuer_only ' || count(*) filter (where outcome = 'issuer_only') || ' unparsed ' || count(*) filter (where outcome = 'unparsed') as r
from int_label_outcome where is_published group by cik, report_date order by cik, report_date
