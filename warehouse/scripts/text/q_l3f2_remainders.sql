-- Text slice L task L3 fix round 2: where the head starts with the level 0 heading once (no second copy), the remainder after
-- the heading. The 47 whose whole text after the industry is the page issuer (the brand is the start of the legal name) against
-- the cut agrees rows: the remainders of 1 or 2 words. Diagnostic only (reads the page). Read-only.
with b as (
    select o.accession, o.context_id, c.issuer_text as page_issuer
        , (select trim(text) from int_position_heading g where g.accession = o.accession and g.context_id = o.context_id and heading_level = 1) as h1
        , (select trim(text) from int_position_heading g where g.accession = o.accession and g.context_id = o.context_id and heading_level = 0) as h0
        , (select r.head from int_label_read r where r.accession = o.accession and r.context_id = o.context_id) as head
    from int_label_outcome o
    join int_page_name_cell c using (accession, context_id)
    where o.is_published and o.cik = '0001837532' and o.outcome = 'split'
)
, k as (
    select *, ltrim(substr(head, length(h1) + 1)) as rest1 from b
)
, m as (
    select *, ltrim(substr(rest1, length(h0) + 1)) as r2 from k
    where starts_with(rest1, coalesce(h0, '~')) and not starts_with(ltrim(substr(rest1, length(h0) + 1)), h0)
)
select case when lower(replace(rest1, ' ', '')) = lower(replace(page_issuer, ' ', '')) then 'brand is part of the legal name'
            when lower(replace(r2, ' ', '')) = lower(replace(page_issuer, ' ', '')) then 'cut agrees' else 'other' end as kind
    , length(r2) - length(replace(r2, ' ', '')) + 1 as r2_words, r2, count(*) as n
from m
where (length(r2) - length(replace(r2, ' ', '')) + 1) <= 2
group by 1, 2, 3 order by 1, 2, n desc
