-- Text slice L task L3 fix round 2: Apollo published positions read as split (head cut). For each, the text after the level 1
-- heading (rest1), whether it starts with the level 0 heading (h0), and what the cut gives (r2 = rest1 without h0 in front).
-- Compared with the page issuer to learn when the brand is in the label: kind = which of rest1 / r2 equals the page issuer
-- (case and spaces ignored). Diagnostic only (the page is read here, never by the models). Read-only.
with b as (
    select o.accession, o.context_id, c.issuer_text as page_issuer, l.label
        , (select trim(text) from int_position_heading g where g.accession = o.accession and g.context_id = o.context_id and heading_level = 1) as h1
        , (select trim(text) from int_position_heading g where g.accession = o.accession and g.context_id = o.context_id and heading_level = 0) as h0
        , (select r.head from int_label_read r where r.accession = o.accession and r.context_id = o.context_id) as head
        , (select p.text from int_label_part p where p.accession = o.accession and p.context_id = o.context_id and p.part = 'issuer') as cut_issuer
    from int_label_outcome o
    join int_label l using (accession, context_id)
    join int_page_name_cell c using (accession, context_id)
    where o.is_published and l.cik = '0001837532' and o.outcome = 'split'
)
, k as (
    select *
        , ltrim(substr(head, length(h1) + 1)) as rest1
        , starts_with(ltrim(substr(head, length(h1) + 1)), coalesce(h0, '~')) as starts_h0
    from b
)
, m as (
    select *
        , ltrim(substr(rest1, length(h0) + 1)) as r2
        , starts_with(ltrim(substr(rest1, length(h0) + 1)), h0) as second_copy
    from k
)
select starts_h0, second_copy
    , case when lower(replace(cut_issuer, ' ', '')) = lower(replace(page_issuer, ' ', '')) then 'cut agrees'
           when lower(replace(rest1, ' ', '')) = lower(replace(page_issuer, ' ', '')) then 'whole rest1 agrees (brand not cut)'
           when lower(replace(r2, ' ', '')) = lower(replace(page_issuer, ' ', '')) then 'r2 agrees'
           else 'other' end as kind
    , count(*) as n, any_value(head) as example_head, any_value(page_issuer) as example_page, any_value(cut_issuer) as example_cut
from m group by 1, 2, 3 order by 1, 2, n desc
