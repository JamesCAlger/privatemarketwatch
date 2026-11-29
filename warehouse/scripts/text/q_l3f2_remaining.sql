-- Text slice L task L3 fix round 2: Apollo published split rows still not agreeing with the printed issuer cell, in two relations
-- (the label issuer is the tail of the page issuer; the label has more in front), the most frequent label / page pairs. Read-only.
select case when length(c.issuer_text) > length(p.text) then 'tail' else 'more' end as relation
    , substr(p.text, 1, 60) as label_issuer, substr(c.issuer_text, 1, 60) as page_issuer
    , (select trim(text) from int_position_heading g where g.accession = o.accession and g.context_id = o.context_id and heading_level = 0) as h0
    , count(*) as n
from int_label_outcome o
join int_label_part p on p.accession = o.accession and p.context_id = o.context_id and p.part = 'issuer'
join int_page_name_cell c on c.accession = o.accession and c.context_id = o.context_id
where o.is_published and o.cik = '0001837532' and o.outcome = 'split'
  and lower(replace(p.text, ' ', '')) <> lower(replace(c.issuer_text, ' ', ''))
  and ((length(c.issuer_text) > length(p.text) and lower(c.issuer_text) like '%' || lower(p.text))
    or (length(p.text) > length(c.issuer_text) and lower(p.text) like '%' || lower(c.issuer_text)))
group by 1, 2, 3, 4 order by n desc limit 40
