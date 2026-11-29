-- L11 fix round 1 (review M2): page cuts whose instrument holds more closing than opening brackets (an unbalanced cut the guard lets through),
-- and label instrument parts of the same shape. Counts by fund.
select 'page' as side, right(cik,4) as cik, count(*) as n, min(instrument_text) as example
from int_page_name_cell
where instrument_cut = 'cut' and length(instrument_text) - length(replace(instrument_text, ')', '')) > length(instrument_text) - length(replace(instrument_text, '(', ''))
group by all
union all
select 'label', right(l.cik,4), count(*), min(p.text)
from int_label_part p join int_label l using (accession, context_id)
where p.part = 'instrument_text' and length(p.text) - length(replace(p.text, ')', '')) > length(p.text) - length(replace(p.text, '(', ''))
group by all
