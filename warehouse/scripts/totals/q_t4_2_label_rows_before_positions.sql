-- T4 defect 2 (measured on the T3 build, before any change): printed total rows (int_page_total_row, status aggregate)
-- whose printed label is text and whose next row with a non-empty cell in the same table is a position's printed row
-- (int_page_position one_row). Per fund and label kind: rows, and examples. Read-only. Run from warehouse/.
with t as (
    select t.*, c.row_in_table as rit
    from int_page_total_row t
    join (select distinct accession, row_index, row_in_table from int_page_cell) c
        on c.accession = t.accession and c.row_index = t.row_index
    where t.status = 'aggregate' and t.printed_label is not null
)
, nxt as (
    select t.accession, t.row_index
        , (select min(c.row_index) from int_page_cell c
           where c.accession = t.accession and c.table_index = t.table_index and c.row_in_table > t.rit) as next_row
    from t
)
, pos as (select distinct accession, row_index from int_page_position where placement_status = 'one_row')
select t.cik, t.label_kind, count(*) as rows_
    , count(distinct t.accession) as filings
    , string_agg(distinct t.printed_label, ' | ')[1:300] as labels
from t
join nxt n on n.accession = t.accession and n.row_index = t.row_index
semi join pos p on p.accession = n.accession and p.row_index = n.next_row
group by 1, 2 order by 1, 2
