-- Text slice L task L3 fix round 3: the head_brand_not_found labels (published) counted by shape, with distinct labels. Companion of
-- q_l3f3_brand_not_found.sql (which lists them one per row). Read-only.
with b as (
    select r.label, r.head
        , (select trim(text) from int_position_heading g where g.accession = o.accession and g.context_id = o.context_id and heading_level = 0) as h0
    from int_label_outcome o join int_label_read r using (accession, context_id)
    where o.is_published and o.unparsed_reason = 'head_brand_not_found'
)
select case when contains(lower(head), lower(h0)) then 'brand heading text later in the head'
            when contains(lower(head), lower(split_part(h0, ' ', 1))) then 'first word of the brand heading in the head'
            else 'brand heading absent from the head' end as shape
    , count(*) as positions, count(distinct label) as distinct_labels, any_value(substr(head, 1, 90)) as example_head, any_value(h0) as example_brand
from b group by 1 order by positions desc
