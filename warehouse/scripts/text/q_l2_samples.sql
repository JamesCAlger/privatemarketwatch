-- Text slice L task L2, 2026-11-27: labels of published positions whose pipe count is odd for the fund and quarter.
-- Read-only.
select right(l.cik, 4) || ' ' || l.report_date || ' p' || (length(l.label) - length(replace(l.label, '|', ''))) || ' ' || l.label as l
from int_label l join int_page_position pp on pp.accession = l.accession and pp.context_id = l.context_id and pp.is_published
where (l.cik = '0001812554' and l.report_date >= '2025-12-31' and (length(l.label) - length(replace(l.label, '|', ''))) <> 2)
   or (l.cik = '0001287750' and l.report_date >= '2026-03-31' and (length(l.label) - length(replace(l.label, '|', ''))) = 0)
order by 1
