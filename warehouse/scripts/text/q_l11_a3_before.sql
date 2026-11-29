-- L11 A3: texts with an asterisk, by fund and place: page issuer / instrument (int_page_name_cell) and label parts, trailing or inside
select 'page_issuer' as src, cik, count(*) filter (where regexp_matches(issuer_text, '\*\s*$')) as trailing, count(*) filter (where issuer_text like '%*%' and not regexp_matches(issuer_text, '\*\s*$')) as inside, any_value(issuer_text) filter (where issuer_text like '%*%') as example from int_page_name_cell group by 2
union all
select 'page_instrument', cik, count(*) filter (where regexp_matches(instrument_text, '\*\s*$')), count(*) filter (where instrument_text like '%*%' and not regexp_matches(instrument_text, '\*\s*$')), any_value(instrument_text) filter (where instrument_text like '%*%') from int_page_name_cell group by 2
union all
select 'label_' || p.part, l.cik, count(*) filter (where regexp_matches(p.text, '\*\s*$')), count(*) filter (where p.text like '%*%' and not regexp_matches(p.text, '\*\s*$')), any_value(p.text) filter (where p.text like '%*%')
from int_label_part p join int_label l using (accession, context_id) where p.part in ('issuer', 'instrument_text') group by 1, 2
order by 1, 2
