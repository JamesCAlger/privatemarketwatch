-- Text slice L task L5 fix round 1 item 3: cause of the HPS issuer `page_longer` rows (the label's issuer is a prefix of the page's).
-- Groups: page issuer holds " - " after the label issuer and the page cut was refused (cut_refusal); page holds " - " and was cut; other.
select right(h.cik, 4) as fund
    , case when starts_with(h.page_value, h.value || ' - ') and c.cut_refusal is not null then 'page keeps " - tail", cut refused: ' || c.cut_refusal
           when starts_with(h.page_value, h.value || ' - ') then 'page keeps " - tail", cut not refused'
           when starts_with(h.page_value, h.value || ' ') then 'label shorter by words'
           else 'other' end as cause
    , count(*) as n, min(h.page_value) as example_page, min(h.value) as example_label
from int_text_name_held h
join int_page_name_cell c on c.accession = h.accession and c.context_id = h.context_id
where h.part = 'issuer' and h.difference_kind = 'page_longer'
group by 1, 2 order by 1, 3 desc
