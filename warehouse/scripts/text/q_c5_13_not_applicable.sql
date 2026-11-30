-- C5 fix round 1 (ruling 24): kind 1 keys where the page's class set differs between q-1 and q but the LABEL does not state the field
-- for a position under the key in both quarters: not applicable, no row. Counted per fund and field (all keys; unique = one valued
-- position under the key in both quarters).
with pos as (select distinct accession, context_id, cik, report_date from int_text_class_read where is_published),
q as (select cik, report_date, lag(report_date) over (partition by cik order by report_date) as prev from (select distinct cik, report_date from pos)),
cmp as (select cik, report_date, prev from q where prev is not null and date_diff('month', prev, report_date) <= 3),
f as (select unnest(['category','lien','instrument_type']) as field),
lbl as (select p.cik, p.report_date, p.accession, p.context_id, nullif(trim(l.label_filed), '') as t from pos p join int_label l using (accession, context_id)),
pc as (select accession, context_id, field, value from int_text_class_read where is_published and source in ('cell','heading','role') and value is not null and field in ('category','lien','instrument_type')),
lc as (select accession, context_id, field, value from int_text_class_source where source = 'label' and value is not null and field in ('category','lien','instrument_type')),
o as (select l.cik, l.report_date, f.field, l.t, l.accession || '/' || l.context_id as pid, pc.value as pv, lc.value as lv
      from lbl l cross join f left join pc on pc.accession = l.accession and pc.context_id = l.context_id and pc.field = f.field
      left join lc on lc.accession = l.accession and lc.context_id = l.context_id and lc.field = f.field where l.t is not null),
g as (select cik, report_date, field, t, list_sort(list_distinct(list(pv) filter (where pv is not null))) as vals,
      count(distinct pid) filter (where pv is not null) as n, count(distinct pid) filter (where lv is not null) as ln from o group by all),
j as (select cur.cik, cur.field, cur.t, cur.n as na, prev.n as nb, cur.ln as lna, prev.ln as lnb
      from g cur join cmp c on c.cik = cur.cik and c.report_date = cur.report_date
      join g prev on prev.cik = cur.cik and prev.report_date = c.prev and prev.field = cur.field and prev.t = cur.t
      where len(cur.vals) > 0 and len(prev.vals) > 0 and cur.vals <> prev.vals)
select cik, field, count(*) as candidates, count(*) filter (where lna = 0 or lnb = 0) as not_applicable,
  count(*) filter (where (lna = 0 or lnb = 0) and na = 1 and nb = 1) as not_applicable_unique,
  count(*) filter (where lna > 0 and lnb > 0) as listed
from j group by all order by 1, 2
