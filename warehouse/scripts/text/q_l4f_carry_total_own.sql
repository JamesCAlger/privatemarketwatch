-- Text slice L task L4 fix round 1 (item 7): the same shape on OWN issuers (a position row whose issuer cell says Total ...). Read-only.
select right(cik, 4) as fund, issuer_origin, count(*) as n, min(issuer_text) as example
from int_page_name_cell where regexp_matches(issuer_text, '(?i)^\s*(sub-?)?total\b|\b(sub-?)?total\s*$') group by 1, 2 order by 1, 2
