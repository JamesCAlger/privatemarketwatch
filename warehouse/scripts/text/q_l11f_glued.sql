-- L11 fix round 1 (M11): the label instrument parts that end in Interest and differ from the page, one row per context, with the read's status.
select p.accession, p.context_id, p.text, p.level, r.status
from int_label_part p join int_label l using (accession, context_id)
left join int_text_name_read r on r.accession = p.accession and r.context_id = p.context_id and r.part = 'instrument_text' and r.is_published
where p.part = 'instrument_text' and l.cik = '0001837532' and regexp_matches(p.text, '(?i)interest$') and r.status = 'differ'
