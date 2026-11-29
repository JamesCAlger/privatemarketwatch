-- L11 A4: Apollo label instrument parts that still hold rate or maturity text, grouped by the text from its first rate-like word, digits made #
with i as (
    select p.accession, p.context_id, p.text, pc.accession is not null as is_published, l.label,
           regexp_extract(p.text, '(?i)(\b(?:interest\s+rate|rate|floor|maturity|sofr|s\s*\+|e\s*\+|[0-9.]+\s*%).*)$', 1) as rate_tail
    from int_label_part p join int_label l using (accession, context_id)
    left join int_page_name_cell pc on pc.accession = p.accession and pc.context_id = p.context_id
    where p.part = 'instrument_text' and l.cik = '0001837532'
)
select regexp_replace(regexp_replace(rate_tail, '[0-9]+(\.[0-9]+)?', '#', 'g'), '\s+', ' ', 'g') as shape, count(*) as parts, count(*) filter (where is_published) as published, any_value(text) as example
from i where rate_tail <> '' group by 1 order by 2 desc limit 40
