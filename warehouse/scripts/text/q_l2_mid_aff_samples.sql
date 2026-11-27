-- Text slice L task L2, 2026-11-27: sample published labels with text after the affiliation phrase (see q_l2_mid_aff.sql).
-- Read-only.
select right(l.cik, 4) || ' ' || l.report_date || ' | ' || l.label as r
from int_label l
join int_page_position pp on pp.accession = l.accession and pp.context_id = l.context_id and pp.is_published
where l.affiliation_text is not null
  and regexp_matches(l.label, '(?i)\|\s*(?:(?:non-|no-)?controlled[ /-]*(?:non-|no-)?affiliat(?:ed|es)(?: issuer| user)?|(?:non-|no-)?affiliated (?:issuer|user))\s+[^\s\d]')
  and l.cik in ('0001803498', '0001812554')
order by l.cik, l.report_date, hash(l.label)
