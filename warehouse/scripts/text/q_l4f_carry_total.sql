-- Text slice L task L4 fix round 1 (item 7): carried issuers whose text looks like a subtotal or total row (starts with
-- Total, Subtotal, Sub-total, or holds "total" as a word), and the longest-tail check: carried issuers that start with a
-- digit-less short label. Per fund the count of carried issuers and of those; examples. Read-only.
select right(cik, 4) as fund, count(*) as carried
    , count(*) filter (where regexp_matches(issuer_text, '(?i)\b(sub-?)?total\b')) as total_like
    , count(*) filter (where regexp_matches(issuer_text, '(?i)^\s*(sub-?)?total\b')) as starts_total
    , min(issuer_text) filter (where regexp_matches(issuer_text, '(?i)\b(sub-?)?total\b')) as example
from int_page_name_cell where issuer_origin = 'carried' group by 1 order by 1
