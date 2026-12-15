-- Slice 6 S1: expected maturity_date outcome per fund and basis when the page read is added before corrections
-- (q_s1_formats.sql parse; tag wins; years outside 1950..2098 unresolved). Over every filed position of
-- int_field_normalised (published and not): today's normalised count, the expected normalised count, and the parts.
-- Also the expected count for test baseline_int_field_normalised_maturity_before_report_date (today 6).
with n as (
    select accession, context_id, cik, report_date, status, value_date
    from main.int_field_normalised where field = 'maturity_date'
), pp as (
    select accession, context_id, is_published, placement_status, row_index, table_index from main.int_page_position
), page as (
    select p.accession, p.context_id, t.text
        , case when regexp_full_match(trim(t.text), '\d{1,2}/\d{1,2}/\d{4}') then 'day'
               when regexp_full_match(trim(t.text), '\d{1,2}/\d{4}') then 'month' end as precision
        , case when regexp_full_match(trim(t.text), '\d{1,2}/\d{1,2}/\d{4}') then try_strptime(trim(t.text), '%m/%d/%Y')::date
               when regexp_full_match(trim(t.text), '\d{1,2}/\d{4}') then last_day(try_strptime('1/' || trim(t.text), '%d/%m/%Y')::date) end as d
    from pp p
    join main.int_text_cell t on t.accession = p.accession and t.row_index = p.row_index and t.table_index = p.table_index
                             and t.header_signature = 'maturitydate'
    where p.placement_status = 'one_row'
), j as (
    select n.*, coalesce(pp.is_published, false) as is_published, pg.text, pg.d, pg.precision
        , case when n.status = 'normalised' then 'tag'
               when pg.d is not null and year(pg.d) between 1950 and 2098 then 'page_' || pg.precision
               when pg.d is not null then 'page_out_of_range'
               when pg.text is not null and upper(trim(pg.text)) = 'N/A' then 'page_na'
               when pg.text is not null then 'page_not_a_date'
               else 'no_cell_or_unplaced' end as outcome
        , case when n.status = 'normalised' then n.value_date
               when pg.d is not null and year(pg.d) between 1950 and 2098 then pg.d end as date_after
    from n
    left join pp on pp.accession = n.accession and pp.context_id = n.context_id
    left join page pg on pg.accession = n.accession and pg.context_id = n.context_id
)
select cik, case when is_published then 'published' else 'unpublished' end as basis
     , count(*) filter (where status = 'normalised') as normalised_today
     , count(*) filter (where date_after is not null) as normalised_after
     , count(*) filter (where outcome = 'page_day') as page_day
     , count(*) filter (where outcome = 'page_month') as page_month
     , count(*) filter (where outcome = 'page_out_of_range') as out_of_range
     , count(*) filter (where outcome = 'page_na') as na
     , count(*) filter (where outcome = 'page_not_a_date') as not_a_date
     , count(*) filter (where outcome = 'no_cell_or_unplaced') as no_cell
     , count(*) filter (where date_after < report_date) as before_report_date_after
from j group by rollup (cik, basis) order by 1 nulls last, 2 nulls last
