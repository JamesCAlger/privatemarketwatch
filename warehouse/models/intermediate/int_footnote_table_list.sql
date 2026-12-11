-- Which footnote list a schedule table's markers are resolved in (text slice F task F1, 2026-12-10). One row per schedule
-- table (int_page_table) that has such a list: (accession, table_index).
-- list_seq: the first list of the filing (int_footnote_printed.list_seq) whose last footnote is printed after the table: the
-- list follows the table, or the table sits inside the list. A table with no list after it has no row.
-- Markers on the table's position rows (int_footnote_mark), column headers, headings and total rows
-- (int_footnote_placement) are all resolved in this one list.
with list as (
    select accession, list_seq, max(position_table_before) as last_position_table_before
    from {{ ref('int_footnote_printed') }}
    where position_table_before is not null
    group by 1, 2
)

select t.accession, t.table_index, t.cik, t.report_date, min(l.list_seq) as list_seq
from {{ ref('int_page_table') }} t
join list l on l.accession = t.accession and l.last_position_table_before >= t.table_index
group by 1, 2, 3, 4
