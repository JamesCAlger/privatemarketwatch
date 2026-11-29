-- L11 A4: the same parts, the 3 words before the rate token and the token's shape
with i as (
    select p.text, pc.accession is not null as is_published,
           regexp_extract(p.text, '(?i)((?:\S+\s+){0,2}(?:S|E|SONIA|SOFR|EURIBOR)\s*\+\s*[0-9]+.*|(?:\S+\s+){0,2}[0-9.]+\s*%.*)$', 1) as lead
    from int_label_part p join int_label l using (accession, context_id)
    left join int_page_name_cell pc on pc.accession = p.accession and pc.context_id = p.context_id
    where p.part = 'instrument_text' and l.cik = '0001837532'
)
select regexp_replace(regexp_replace(lead, '[0-9]+(\.[0-9]+)?', '#', 'g'), '\s+', ' ', 'g') as shape, count(*) as parts
from i where lead <> '' group by 1 order by 2 desc limit 40
