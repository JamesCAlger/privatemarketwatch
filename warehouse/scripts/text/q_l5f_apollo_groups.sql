-- Text slice L task L5 fix round 1 item 3: cause groups of the Apollo issuer disagreements of kind different or page_longer (post L3 fix round 2).
select case
        when o.outcome = 'unparsed' then '1 label unparsed (whole label read as the issuer): ' || coalesce(o.unparsed_reason, '')
        when ends_with(lower(h.page_value), lower(h.value)) then '2 label issuer is the END of the page issuer (front lost)'
        when ends_with(lower(h.value), lower(h.page_value)) then '3 page issuer is the END of the label issuer (extra front text in the label)'
        when starts_with(h.page_value, h.value) then '4 label issuer is the start of the page issuer (end lost)'
        else '5 spelled differently' end as cause
    , count(*) as n, min(h.page_value) as example_page, min(h.value) as example_label
from int_text_name_held h
join int_label_outcome o on o.accession = h.accession and o.context_id = h.context_id
where h.part = 'issuer' and h.cik = (select cik from int_text_name_held where cik like '%7532' limit 1)
  and h.difference_kind in ('different', 'page_longer')
group by 1 order by 1, 2 desc
