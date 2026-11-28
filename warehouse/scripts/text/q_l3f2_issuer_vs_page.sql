-- Text slice L task L3 fix round 2: Apollo published positions by outcome of the label split, with the label issuer part against the
-- printed issuer cell (page read here only to measure, never by the models; case and spaces ignored). agree = same text. Read-only.
select o.outcome, coalesce(o.unparsed_reason, '-') as reason
    , case when lower(replace(p.text, ' ', '')) = lower(replace(c.issuer_text, ' ', '')) then 'issuer agrees'
           when length(c.issuer_text) > length(p.text) and lower(c.issuer_text) like '%' || lower(p.text) then 'label is the tail of the page issuer'
           when length(p.text) > length(c.issuer_text) and lower(p.text) like '%' || lower(c.issuer_text) then 'label has more than the page issuer'
           else 'other' end as relation
    , count(*) as n
from int_label_outcome o
join int_label_part p on p.accession = o.accession and p.context_id = o.context_id and p.part = 'issuer'
join int_page_name_cell c on c.accession = o.accession and c.context_id = o.context_id
where o.is_published and o.cik = '0001837532'
group by 1, 2, 3 order by 1, 2, n desc
