-- L11 fix round 1 (I1, M11): Apollo label instrument parts that end in the word Interest, published or not, with the read's status where published;
-- and the M11 shapes: a rate text that holds a second copy of label text, no space before the rate token ("RevolverS+475,"), "DrawInterest".
with p as (
    select p.accession, p.context_id, p.text, l.cik from int_label_part p join int_label l using (accession, context_id)
    where p.part = 'instrument_text' and l.cik = '0001837532'
)
select 'ends_interest' as shape, coalesce(r.status, 'unpublished') as status, count(*) as n, min(p.text) as example
from p left join int_text_name_read r on r.accession = p.accession and r.context_id = p.context_id and r.part = 'instrument_text' and r.is_published
where regexp_matches(p.text, '(?i)interest$') group by all
union all
select 'no_space_before_token', '', count(*), min(text) from p where regexp_matches(text, '[a-z][A-Z]{1,6}\s*\+\s*\d') group by all
union all
select 'glued_interest', '', count(*), min(text) from p where regexp_matches(text, '[a-z]Interest$') group by all
union all
select 'rate_text_with_label_copy', '', count(*), min(t.text)
from int_label_part t join int_label l using (accession, context_id)
where l.cik = '0001837532' and t.part = 'rate_text' and regexp_matches(t.text, '\d{4}[A-Z][a-z]')
group by all
