-- Slice 6 S1: the cmp_rate maturity rows predicted production_empty (q_s1_cmp_predict.sql): this layer would hold a
-- page date, production holds none. Per basis, fund and table signature of the page row: rows, filings, dates, an example.
with pos as (
    select accession, context_id, row_index, table_index
    from main.int_page_position where placement_status = 'one_row'
), page as (
    select p.accession, p.context_id, t.text, t.table_signature
        , case when regexp_full_match(trim(t.text), '\d{1,2}/\d{1,2}/\d{4}') then try_strptime(trim(t.text), '%m/%d/%Y')::date
               when regexp_full_match(trim(t.text), '\d{1,2}/\d{4}') then last_day(try_strptime('1/' || trim(t.text), '%d/%m/%Y')::date) end as d
    from pos p
    join main.int_text_cell t on t.accession = p.accession and t.row_index = p.row_index and t.table_index = p.table_index
                             and t.header_signature = 'maturitydate'
)
select r.basis, r.cik, left(pg.table_signature, 90) as table_signature
     , count(*) as n, count(distinct r.accession) as filings, min(r.report_date) as first_date, max(r.report_date) as last_date
     , any_value(r.accession || ' ' || r.context_id || ' ' || pg.text) as example
from main.cmp_rate r
join page pg on pg.accession = r.accession and pg.context_id = r.context_id
where r.field = 'maturity_date' and r.date_new is null and r.date_production is null
  and pg.d is not null and year(pg.d) between 1950 and 2098
group by all order by 1, 2, n desc
