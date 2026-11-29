-- L11 A3: where an asterisk still stands or stood: the label issuer parts with a trailing asterisk (Apollo), their published flag, and the read's status for them; page texts with a trailing asterisk now
select 'label parts with trailing asterisk' as k, count(*) as n, count(*) filter (where pc.accession is not null) as published,
       string_agg(distinct coalesce(r.status, 'no read row'), ',') as read_status
from int_label_part p join int_label l using (accession, context_id)
left join int_page_name_cell pc on pc.accession = p.accession and pc.context_id = p.context_id
left join int_text_name_read r on r.accession = p.accession and r.context_id = p.context_id and r.part = 'issuer'
where p.part = 'issuer' and regexp_matches(p.text, '\*\s*$')
union all
select 'page issuer or instrument with trailing asterisk', count(*), 0, '' from int_page_name_cell where regexp_matches(coalesce(issuer_text, ''), '\*\s*$') or regexp_matches(coalesce(instrument_text, ''), '\*\s*$')
union all
select 'read values (published) with an asterisk inside', count(*), 0, '' from int_text_name_read where is_published and part in ('issuer', 'instrument_text') and value like '%*%'
