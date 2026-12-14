-- Slice 6 S1 "done when" count, predicted: published positions with a maturity per fund, this layer today, this layer
-- after the page read (int_field_corrected value_date, else the page date of q_s1_formats.sql, years 1950..2098), and
-- production (cmp_rate published rows with date_production). cmp_rate leaves out the excluded quarters; the first
-- columns count every published position of int_row_corrected.
with pub as (select accession, context_id, cik from main.int_row_corrected where is_published),
pos as (select accession, context_id, row_index, table_index from main.int_page_position where placement_status = 'one_row'),
page as (
    select p.accession, p.context_id
        , case when regexp_full_match(trim(t.text), '\d{1,2}/\d{1,2}/\d{4}') then try_strptime(trim(t.text), '%m/%d/%Y')::date
               when regexp_full_match(trim(t.text), '\d{1,2}/\d{4}') then last_day(try_strptime('1/' || trim(t.text), '%d/%m/%Y')::date) end as d
    from pos p join main.int_text_cell t on t.accession = p.accession and t.row_index = p.row_index
        and t.table_index = p.table_index and t.header_signature = 'maturitydate'
), ours as (
    select u.cik, count(*) as published
        , count(f.value_date) as with_maturity_today
        , count(coalesce(f.value_date, case when year(pg.d) between 1950 and 2098 then pg.d end)) as with_maturity_after
    from pub u
    left join main.int_field_corrected f on f.accession = u.accession and f.context_id = u.context_id and f.field = 'maturity_date'
    left join page pg on pg.accession = u.accession and pg.context_id = u.context_id
    group by 1
), cmp as (
    select cik, count(*) as cmp_rows, count(date_production) as production_with_maturity
    from main.cmp_rate where field = 'maturity_date' and basis = 'published' group by 1
)
select o.*, c.cmp_rows, c.production_with_maturity
from ours o left join cmp c using (cik)
union all
select 'total', sum(published), sum(with_maturity_today), sum(with_maturity_after), sum(cmp_rows), sum(production_with_maturity)
from ours o left join cmp c using (cik)
order by 1
