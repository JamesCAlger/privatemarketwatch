-- Slice I task I0 (a), dated layout: per fund and quarter, at the fund's industry level (Apollo 1, the others 0; from
-- q_i0_10), the distinct heading texts (cleaned and case-folded as in q_i0_11), how many are new against the fund's
-- previous quarter and how many of the previous quarter's are gone, the positions under a new text, and the table
-- signatures of the positions' printed tables (int_page_schedule.table_signature, shown as the first 6 characters of its md5; a changed list marks a layout change).
with pos as (
    select r.accession, r.context_id, r.cik, r.report_date from int_row_corrected r where r.is_published
)
, h as (
    select p.cik, p.report_date, p.accession, p.context_id
        , lower(trim(regexp_replace(regexp_replace(regexp_replace(regexp_replace(h.text,
            '(\s*\(\d{1,3}\))+\s*$', ''), '\s*\(\s*continued\s*[)0]?\s*$', '', 'i'), '(\s*\(\d{1,3}\))+\s*$', ''),
            '\s+', ' ', 'g'))) as k
    from int_position_heading h join pos p using (accession, context_id)
    where h.heading_level = case when p.cik = '0001837532' then 1 else 0 end
)
, qt as (select distinct cik, report_date, k from h)
, qd as (
    select cik, report_date, dense_rank() over (partition by cik order by report_date) as qn from (select distinct cik, report_date from qt)
)
, qt2 as (select qt.*, qd.qn from qt join qd using (cik, report_date))
, sig as (
    select p.cik, p.report_date, string_agg(distinct left(md5(s.table_signature), 6), ',' order by left(md5(s.table_signature), 6)) as signatures
    from pos p
    join int_page_position pp using (accession, context_id)
    join int_page_schedule s on s.accession = pp.accession and s.table_index = pp.table_index
    group by 1, 2
)
select a.cik, a.report_date, count(*) as texts,
    count(*) filter (where not exists (select 1 from qt2 b where b.cik = a.cik and b.qn = a.qn - 1 and b.k = a.k) and a.qn > 1) as new_texts,
    (select count(*) from qt2 b where b.cik = a.cik and b.qn = a.qn - 1
        and not exists (select 1 from qt2 c where c.cik = a.cik and c.qn = a.qn and c.k = b.k)) as gone_texts,
    (select count(*) from h where h.cik = a.cik and h.report_date = a.report_date and a.qn > 1
        and not exists (select 1 from qt2 b where b.cik = a.cik and b.qn = a.qn - 1 and b.k = h.k)) as positions_new_text,
    any_value(s.signatures) as signatures
from qt2 a left join sig s using (cik, report_date)
group by a.cik, a.report_date, a.qn order by 1, 2
