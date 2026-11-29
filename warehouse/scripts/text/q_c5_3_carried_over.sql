-- C5: share of label texts carried over unchanged from q-1 to q, per fund, over comparable quarter pairs.
-- positions_with_label_in_prev: positions in q whose filed label text also appears on some position of q-1 (share of positions in q).
-- distinct_texts: the same on distinct label texts. printed pair: the same for the printed issuer + instrument pair (comparison).
with q as (select distinct cik, report_date from int_text_class_read where is_published),
cmp as (select cik, report_date, prev from (select cik, report_date, lag(report_date) over (partition by cik order by report_date) as prev from q) where prev is not null and date_diff('month', prev, report_date) <= 3),
pos as (select distinct accession, context_id, cik, report_date from int_text_class_read where is_published),
lab as (select p.cik, p.report_date, p.accession, p.context_id, nullif(trim(l.label_filed), '') as t from pos p join int_label l using (accession, context_id)),
labs as (select distinct cik, report_date, t from lab where t is not null),
a as (
  select c.cik, count(*) as positions_in_q, count(*) filter (where exists (select 1 from labs b where b.cik = c.cik and b.report_date = c.prev and b.t = l.t)) as positions_carried
  from cmp c join lab l on l.cik = c.cik and l.report_date = c.report_date where l.t is not null group by 1),
b as (
  select c.cik, count(*) as texts_in_q, count(*) filter (where exists (select 1 from labs x where x.cik = c.cik and x.report_date = c.prev and x.t = s.t)) as texts_carried
  from cmp c join labs s on s.cik = c.cik and s.report_date = c.report_date group by 1),
nm as (select accession, context_id,
  max(nullif(trim(value), '')) filter (where part = 'issuer' and source = 'page') as i,
  max(nullif(trim(value), '')) filter (where part = 'instrument_text' and source = 'page') as n from int_text_name_read group by 1, 2),
pr as (select p.cik, p.report_date, nm.i || ' | ' || nm.n as t from pos p join nm using (accession, context_id) where nm.i is not null and nm.n is not null),
prs as (select distinct cik, report_date, t from pr),
d as (
  select c.cik, count(*) as printed_positions_in_q, count(*) filter (where exists (select 1 from prs b where b.cik = c.cik and b.report_date = c.prev and b.t = l.t)) as printed_carried
  from cmp c join pr l on l.cik = c.cik and l.report_date = c.report_date group by 1)
select a.cik, a.positions_in_q, a.positions_carried, round(100.0 * a.positions_carried / a.positions_in_q, 2) as pct_positions,
  b.texts_in_q, b.texts_carried, round(100.0 * b.texts_carried / b.texts_in_q, 2) as pct_texts,
  d.printed_positions_in_q, d.printed_carried, round(100.0 * d.printed_carried / d.printed_positions_in_q, 2) as pct_printed
from a join b using (cik) left join d using (cik) order by 1
