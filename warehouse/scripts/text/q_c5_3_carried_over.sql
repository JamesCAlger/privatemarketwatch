-- C5 (fix round 1): share of positions in q whose filed label text also appears on some position of q-1, per fund, comparable pairs only.
-- raw: the label as filed (trimmed). normalised: lower case, only a-z and 0-9 (the form of macro text_alnum_key). The printed pair
-- (issuer | instrument, as printed) for comparison.
with q as (select distinct cik, report_date from int_text_class_read where is_published),
cmp as (select cik, report_date, prev from (select cik, report_date, lag(report_date) over (partition by cik order by report_date) as prev from q) where prev is not null and date_diff('month', prev, report_date) <= 3),
pos as (select distinct accession, context_id, cik, report_date from int_text_class_read where is_published),
lab as (select p.cik, p.report_date, nullif(trim(l.label_filed), '') as t, nullif(regexp_replace(lower(l.label_filed), '[^a-z0-9]', '', 'g'), '') as tn from pos p join int_label l using (accession, context_id)),
labs as (select distinct cik, report_date, t, tn from lab),
a as (
  select c.cik, count(*) filter (where l.t is not null) as positions_in_q,
    count(*) filter (where l.t is not null and exists (select 1 from labs b where b.cik = c.cik and b.report_date = c.prev and b.t = l.t)) as carried_raw,
    count(*) filter (where l.tn is not null) as positions_norm,
    count(*) filter (where l.tn is not null and exists (select 1 from labs b where b.cik = c.cik and b.report_date = c.prev and b.tn = l.tn)) as carried_norm
  from cmp c join lab l on l.cik = c.cik and l.report_date = c.report_date group by 1),
nm as (select accession, context_id,
  max(nullif(trim(value), '')) filter (where part = 'issuer' and source = 'page') as i,
  max(nullif(trim(value), '')) filter (where part = 'instrument_text' and source = 'page') as n from int_text_name_read group by 1, 2),
pr as (select p.cik, p.report_date, nm.i || ' | ' || nm.n as t from pos p join nm using (accession, context_id) where nm.i is not null and nm.n is not null),
prs as (select distinct cik, report_date, t from pr),
d as (
  select c.cik, count(*) as printed_positions_in_q, count(*) filter (where exists (select 1 from prs b where b.cik = c.cik and b.report_date = c.prev and b.t = l.t)) as printed_carried
  from cmp c join pr l on l.cik = c.cik and l.report_date = c.report_date group by 1)
select a.cik, a.positions_in_q, a.carried_raw, round(100.0 * a.carried_raw / a.positions_in_q, 2) as pct_raw,
  a.carried_norm, round(100.0 * a.carried_norm / a.positions_norm, 2) as pct_normalised,
  d.printed_positions_in_q, round(100.0 * d.printed_carried / d.printed_positions_in_q, 2) as pct_printed
from a left join d using (cik) order by 1
