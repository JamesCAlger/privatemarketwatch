-- Text slice L task L3 fix round 2: Apollo issuer differences of kind different (all quarters, published). Groups by the
-- relation of the label's issuer part (value) to the page issuer (page_value), and, where the label issuer is the tail of
-- the page issuer, by what the lost front text is against the printed headings. The page is read here to find the cause,
-- never by the models. Read-only.
with d as (
    select h.accession, h.context_id, h.report_date, h.page_value, h.value, l.label
        , (select trim(text) from int_position_heading g where g.accession = h.accession and g.context_id = h.context_id and heading_level = 1) as h1
        , (select trim(text) from int_position_heading g where g.accession = h.accession and g.context_id = h.context_id and heading_level = 0) as h0
    from int_text_name_held h join int_label l using (accession, context_id)
    where h.part = 'issuer' and h.difference_kind = 'different' and h.cik = '0001837532'
)
, g as (
    select *
        , case when length(page_value) > length(value) and lower(page_value) like '%' || lower(value) then 'label is the tail of the page issuer'
               when length(value) > length(page_value) and lower(value) like '%' || lower(page_value) then 'label ends with the page issuer, has more in front'
               when lower(value) like '%' || lower(page_value) || '%' then 'label holds the page issuer inside'
               else 'neither contains the other' end as relation
    from d
)
, k as (
    select *
        , case when relation = 'label is the tail of the page issuer'
               then trim(substr(page_value, 1, length(page_value) - length(value))) end as lost
    from g
)
select relation
    , case when lost is null then ''
           when lower(lost) = lower(coalesce(h0, '~')) then 'lost = the brand heading'
           when starts_with(lower(page_value), lower(coalesce(h0, '~'))) then 'page issuer starts with the brand heading (the heading is a prefix of the legal name)'
           else 'lost is something else' end as grp
    , count(*) as n, any_value(label) as example_label, any_value(page_value) as example_page, any_value(value) as example_label_issuer
    , any_value(h1) as ex_h1, any_value(h0) as ex_h0
from k group by 1, 2 order by n desc
