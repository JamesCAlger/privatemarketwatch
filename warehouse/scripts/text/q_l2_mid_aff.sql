-- Text slice L task L2, 2026-11-27: published labels whose affiliation phrase has text after it (the instrument follows
-- the affiliation: "Issuer | Non-Affiliated Issuer First lien ..."), per fund and quarter, and the same for a row
-- number after the affiliation phrase. Read-only.
select right(l.cik, 4) || ' ' || l.report_date
    || ' aff_then_text ' || count(*) filter (where regexp_matches(l.label, '(?i)\|\s*(?:(?:non-|no-)?controlled[ /-]*(?:non-|no-)?affiliat(?:ed|es)(?: issuer| user)?|(?:non-|no-)?affiliated (?:issuer|user))\s+[^\s\d]'))
    || ' aff_then_number ' || count(*) filter (where regexp_matches(l.label, '(?i)\|\s*(?:(?:non-|no-)?controlled[ /-]*(?:non-|no-)?affiliat(?:ed|es)(?: issuer| user)?|(?:non-|no-)?affiliated (?:issuer|user))\s+\d{1,2}$'))
    || ' aff_then_pipe ' || count(*) filter (where regexp_matches(l.label, '(?i)\|\s*(?:(?:non-|no-)?controlled[ /-]*(?:non-|no-)?affiliat(?:ed|es)(?: issuer| user)?|(?:non-|no-)?affiliated (?:issuer|user))\s*\|')) as r
from int_label l
join int_page_position pp on pp.accession = l.accession and pp.context_id = l.context_id and pp.is_published
where l.affiliation_text is not null
group by l.cik, l.report_date having count(*) filter (where regexp_matches(l.label, '(?i)\|\s*(?:(?:non-|no-)?controlled[ /-]*(?:non-|no-)?affiliat(?:ed|es)(?: issuer| user)?|(?:non-|no-)?affiliated (?:issuer|user))\s*[^\s|]')) > 0
order by l.cik, l.report_date
