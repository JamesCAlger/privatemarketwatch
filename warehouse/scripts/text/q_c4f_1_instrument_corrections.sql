-- C4 fix round 1: instrument-text name corrections on published positions: status, whether the value differs from the read's page value
select n.cik, n.status, n.has_page_row, n.differs_from_page, count(*) n
  , count(*) filter (where r.accession is not null) in_read
from int_name_corrected n
left join (select distinct accession, context_id from int_text_class_read) r on r.accession = n.accession and r.context_id = n.context_id
where n.field = 'instrument_text' and n.is_published and n.correction_id is not null
group by all order by 1, 2
