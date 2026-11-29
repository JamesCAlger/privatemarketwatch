-- Text slice L task L3 fix round 3: the published labels read as head_brand_not_found (L6 worklist), one row per label, by shape of the
-- label against the printed brand heading (level 0) and industry heading (level 1). The whole core is their issuer (untested).
-- shape: 'brand heading text later in the head' (the label prints the brand, but not right after the industry); 'first word of the brand
-- heading in the head' (spelled differently); 'brand heading absent from the head' (the label omits the brand or spells it very
-- differently). Read-only.
with b as (
    select o.report_date, r.label, r.head
        , (select trim(text) from int_position_heading g where g.accession = o.accession and g.context_id = o.context_id and heading_level = 1) as h1
        , (select trim(text) from int_position_heading g where g.accession = o.accession and g.context_id = o.context_id and heading_level = 0) as h0
    from int_label_outcome o join int_label_read r using (accession, context_id)
    where o.is_published and o.unparsed_reason = 'head_brand_not_found'
)
select case when contains(lower(head), lower(h0)) then 'brand heading text later in the head'
            when contains(lower(head), lower(split_part(h0, ' ', 1))) then 'first word of the brand heading in the head'
            else 'brand heading absent from the head' end as shape
    , report_date, h1, h0, substr(head, 1, 100) as head
from b order by shape, h0, report_date
