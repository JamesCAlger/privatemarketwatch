-- C5 fix round 1: kind 1 rows (unique key) whose position in q is ALSO a C4 label_differs (label_check = differ on that field): the label
-- kept the class while the page moved. Ten, spread over funds (the first by quarter within each fund, then fund order).
with k as (select * from int_text_class_freshness where kind = 'page_class_changed_label_same' and key_is_unique),
l as (select p.accession, p.context_id, p.cik, p.report_date, nullif(trim(i.label_filed), '') as t
      from (select distinct accession, context_id, cik, report_date from int_text_class_read where is_published) p join int_label i using (accession, context_id)),
r as (select accession, context_id, field, label_check from int_text_class_read where is_published),
j as (select distinct k.cik, k.report_date, k.field, k.key_text, k.values_before, k.values_after
      from k join l on l.cik = k.cik and l.report_date = k.report_date and l.t = k.key_text
      join r on r.accession = l.accession and r.context_id = l.context_id and r.field = k.field and r.label_check = 'differ'),
n as (select *, row_number() over (partition by cik order by report_date, field, key_text) as rn from j)
select cik, report_date, field, left(key_text, 110) as label_text, values_before as page_before, values_after as page_after, rn
from n order by rn, cik, report_date limit 10
