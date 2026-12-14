-- Slice 6 S1: for each filing holding predicted production_empty maturity rows that are not past-dated
-- (q_s1_prod_empty_past.sql), how many of the filing's cmp_rate maturity rows production fills at all, and from which
-- source. Shows whether production missed whole filings or tables, or single rows.
with pos as (
    select accession, context_id, row_index, table_index from main.int_page_position where placement_status = 'one_row'
), page as (
    select p.accession, p.context_id, t.table_signature
        , case when regexp_full_match(trim(t.text), '\d{1,2}/\d{1,2}/\d{4}') then try_strptime(trim(t.text), '%m/%d/%Y')::date
               when regexp_full_match(trim(t.text), '\d{1,2}/\d{4}') then last_day(try_strptime('1/' || trim(t.text), '%d/%m/%Y')::date) end as d
    from pos p
    join main.int_text_cell t on t.accession = p.accession and t.row_index = p.row_index and t.table_index = p.table_index
                             and t.header_signature = 'maturitydate'
), r as (
    select c.*, pg.d, pg.table_signature from main.cmp_rate c left join page pg using (accession, context_id)
    where c.field = 'maturity_date'
), gap as (
    select distinct accession from r
    where date_new is null and date_production is null and d is not null and year(d) between 1950 and 2098 and d >= report_date
)
select r.cik, r.basis, r.report_date, r.accession, left(r.table_signature, 60) as table_signature
     , count(*) filter (where r.d is not null) as page_dated
     , count(*) filter (where r.d is not null and r.date_production is not null) as production_filled
     , count(*) filter (where r.d is not null and r.date_production is null and r.date_new is null) as production_empty
from r semi join gap g on g.accession = r.accession
group by all having count(*) filter (where r.d is not null and r.date_production is null and r.date_new is null) > 0
order by 1, 2, 3
