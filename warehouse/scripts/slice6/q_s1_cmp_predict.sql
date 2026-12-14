-- Slice 6 S1: cmp_rate field maturity_date today, and the outcome predicted when this layer takes the page date where it
-- holds none (q_s1_formats.sql parse; tag and corrections unchanged; out-of-range years 1950..2098 not stored). Per basis
-- and fund: outcome and cause today -> predicted outcome. Predicted 'differs' rows have no cause rule yet.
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
), c as (
    select r.*, pg.text as page_text
        , case when pg.d is not null and year(pg.d) between 1950 and 2098 then pg.d end as page_date
    from main.cmp_rate r
    left join page pg on pg.accession = r.accession and pg.context_id = r.context_id
    where r.field = 'maturity_date'
), pred as (
    select *
        , coalesce(date_new, page_date) as date_after
        , case when coalesce(date_new, page_date) is null and date_production is null then 'both_empty'
               when coalesce(date_new, page_date) is null then 'new_empty'
               when date_production is null then 'production_empty'
               when coalesce(date_new, page_date) = date_production then 'equal'
               else 'differs' end as outcome_after
    from c
)
select basis, cik, outcome, coalesce(cause || '|' || cause_detail, '') as cause_today, outcome_after
     , coalesce(production_source, '') as production_source, count(*) as n
from pred group by all order by 1, 2, 3, 4, 5
