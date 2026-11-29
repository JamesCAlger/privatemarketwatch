-- Text slice L task L5 fix round 1 item 3: cause of the HPS issuer disagreements of kind different or page_longer (post fixes), with the
-- label's rule, the page cut refusal and the cell tail. Read-only.
select h.difference_kind
    , case when c.cut_refusal is not null and starts_with(h.page_value, h.value || ' - ') then 'page cut refused (' || c.cut_refusal || '); label split cut the same cell at the dash'
           when starts_with(h.page_value, h.value || ' ') then 'label issuer is the page issuer minus trailing words'
           else 'spelled differently' end as cause
    , count(*) as n, min(h.page_value) as example_page, min(h.value) as example_label, count(distinct h.context_id) as contexts
from int_text_name_held h
join int_page_name_cell c on c.accession = h.accession and c.context_id = h.context_id
where h.part = 'issuer' and h.cik like '%8126' and h.difference_kind in ('different', 'page_longer')
group by 1, 2 order by 1, 3 desc
