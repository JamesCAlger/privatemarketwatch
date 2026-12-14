-- Slice 6 S1: predicted production_empty maturity rows (q_s1_prod_empty.sql), split by whether the page date is before
-- the report date (production downgrades a past-dated printed maturity: pipeline/bdc_xbrl_html_bridge.py
-- apply_maturity_signature) and by production's own maturity_date_source on the row.
with pos as (
    select accession, context_id, row_index, table_index
    from main.int_page_position where placement_status = 'one_row'
), page as (
    select p.accession, p.context_id, t.text
        , case when regexp_full_match(trim(t.text), '\d{1,2}/\d{1,2}/\d{4}') then try_strptime(trim(t.text), '%m/%d/%Y')::date
               when regexp_full_match(trim(t.text), '\d{1,2}/\d{4}') then last_day(try_strptime('1/' || trim(t.text), '%d/%m/%Y')::date) end as d
    from pos p
    join main.int_text_cell t on t.accession = p.accession and t.row_index = p.row_index and t.table_index = p.table_index
                             and t.header_signature = 'maturitydate'
)
select r.basis, r.cik, pg.d < r.report_date as page_before_report_date, coalesce(r.production_source, '') as production_source
     , count(*) as n
from main.cmp_rate r
join page pg on pg.accession = r.accession and pg.context_id = r.context_id
where r.field = 'maturity_date' and r.date_new is null and r.date_production is null
  and pg.d is not null and year(pg.d) between 1950 and 2098
group by all order by 1, 2, 3
