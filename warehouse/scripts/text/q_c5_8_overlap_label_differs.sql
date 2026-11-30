-- C5: of kind 1 (page class changed, label same) keys, how many positions in q are also a label_differs in C4 (label kept the old class while the page moved)
with f as (
  select distinct cik, report_date, field, key_text from int_text_class_freshness where kind = 'page_class_changed_label_same'),
l as (select p.cik, p.report_date, p.accession, p.context_id, nullif(trim(i.label_filed), '') as t from (select distinct accession, context_id, cik, report_date from int_text_class_read where is_published) p join int_label i using (accession, context_id)),
r as (select accession, context_id, field, label_check from int_text_class_read where is_published)
select f.cik, count(distinct f.cik || f.report_date || f.field || f.key_text) as kind1_keys,
  count(distinct f.cik || f.report_date || f.field || f.key_text) filter (where r.label_check = 'differ') as keys_with_label_differs_in_q,
  count(*) filter (where r.label_check = 'differ') as positions_label_differs
from f join l on l.cik = f.cik and l.report_date = f.report_date and l.t = f.key_text
join r on r.accession = l.accession and r.context_id = l.context_id and r.field = f.field
group by 1 order by 1
