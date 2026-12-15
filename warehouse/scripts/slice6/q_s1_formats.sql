-- Slice 6 S1: the planned page read, run as a query. Published positions placed on one row (int_page_position one_row),
-- the int_text_cell text of the column whose header_signature is 'maturitydate' in the position's table. Per fund and
-- text pattern (digits as 9): positions, how the planned parse reads it, how many fall outside 1950..2098, how many are
-- before the report date. Parse: m/d/yyyy -> day; m/yyyy -> month, last day of the month (production's convention).
with pos as (
    select accession, context_id, cik, report_date, row_index, table_index
    from main.int_page_position where placement_status = 'one_row' and is_published
), cell as (
    select p.*, t.text, t.n_cells
    from pos p
    left join main.int_text_cell t
      on t.accession = p.accession and t.row_index = p.row_index and t.table_index = p.table_index
     and t.header_signature = 'maturitydate'
), parsed as (
    select *
        , case when regexp_full_match(trim(text), '\d{1,2}/\d{1,2}/\d{4}') then 'day'
               when regexp_full_match(trim(text), '\d{1,2}/\d{4}') then 'month' end as precision
        , case when regexp_full_match(trim(text), '\d{1,2}/\d{1,2}/\d{4}') then try_strptime(trim(text), '%m/%d/%Y')::date
               when regexp_full_match(trim(text), '\d{1,2}/\d{4}') then last_day(try_strptime('1/' || trim(text), '%d/%m/%Y')::date) end as d
    from cell
)
select cik, coalesce(regexp_replace(text, '[0-9]', '9', 'g'), '(no cell)') as pattern, precision
     , count(*) as positions
     , count(*) filter (where precision is not null and d is null) as pattern_ok_not_a_date
     , count(*) filter (where d is not null and (year(d) < 1950 or year(d) >= 2099)) as out_of_range
     , count(*) filter (where d < report_date) as before_report_date
     , count(*) filter (where n_cells > 1) as two_cells
     , any_value(text) as example
from parsed group by all order by 1, positions desc
