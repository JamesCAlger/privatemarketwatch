-- Text slice L measurement 2, 2026-11-26: the first three column headers of the schedule tables that hold published
-- positions, per fund, with the quarters they cover. Read-only.
with t as (
    select distinct pp.accession, pp.table_index from int_page_position pp where pp.is_published
)
, c as (
    select col.cik, col.report_date, col.accession, col.table_index, col.column_index
        , lower(regexp_replace(coalesce(col.header_text, '') || coalesce('/' || col.sub_header_text, ''), '\s+', ' ', 'g')) as h
    from int_page_column col semi join t using (accession, table_index)
)
, first3 as (
    select cik, report_date, accession, table_index
        , string_agg(h, ' || ' order by column_index) filter (where column_index <= 2) as first_cols
    from c group by 1, 2, 3, 4
)
select cik, left(first_cols, 120) as first_cols, min(report_date) as first_q, max(report_date) as last_q, count(*) as tables
from first3 group by 1, 2 order by 1, tables desc
