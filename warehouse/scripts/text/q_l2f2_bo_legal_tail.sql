-- Text slice L task L2 fix round 2: Blue Owl instrument texts (comma format) that end in a legal-form word, distinct, with the count of contexts and of published labels. Read-only.
select p.text || ' : contexts ' || count(*) || ' published ' || count(*) filter (where o.is_published) as r
from int_label_part p join int_label_outcome o using (accession, context_id)
join int_label_read r using (accession, context_id)
where p.part = 'instrument_text' and r.cik like '%2554' and r.report_date <= '2026-03-31'
  and regexp_matches(p.text, '(?i)(?:\bllc|\binc\.?|\bcorp\.?|\bcorporation|\bl\.?p\.?|\bltd\.?|\blimited|\bholdings?|\bcompany|\bco\.?|\bplc|\bs\.?a\.?|\bb\.?v\.?|\bgmbh|\bpartners|\btrust|\bfund)$')
group by p.text order by count(*) desc
