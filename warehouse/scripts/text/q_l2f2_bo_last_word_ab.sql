-- Text slice L task L2 fix round 2: Blue Owl instrument texts whose last word is a single letter (distinct). Read-only.
select distinct p.text as r
from int_label_part p join int_label_read r using (accession, context_id)
where p.part = 'instrument_text' and r.cik like '%2554' and r.report_date <= '2026-03-31' and regexp_matches(trim(p.text), '\s[A-Za-z]$')
