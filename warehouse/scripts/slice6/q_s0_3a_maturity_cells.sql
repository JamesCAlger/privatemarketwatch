-- Slice 6 S0 item 3a: published positions placed on a page row, and the cell of that row in a column whose header
-- names a maturity. Per fund: positions, placed, with a maturity cell, cell shaped as a date, other shapes.
with mcol as (
    select accession, table_index, column_index, header_text
    from main.int_page_column
    where regexp_matches(lower(coalesce(header_text, '') || ' ' || coalesce(sub_header_text, '')), 'maturity')
), cell as (
    select c.accession, c.row_index, c.text, c.shape, m.header_text
         , row_number() over (partition by c.accession, c.row_index order by c.column_index) as rn
         , count(*) over (partition by c.accession, c.row_index) as n_cells
    from main.int_page_cell_column c
    join mcol m on m.accession = c.accession and m.table_index = c.table_index and m.column_index = c.column_index
)
select p.cik
     , count(*) as published
     , count(*) filter (where p.row_index is not null) as placed
     , count(*) filter (where c.row_index is not null) as with_maturity_cell
     , count(*) filter (where c.shape = 'date') as cell_is_date
     , count(*) filter (where c.row_index is not null and c.shape <> 'date') as cell_other_shape
     , count(*) filter (where c.n_cells > 1) as rows_with_two_cells
     , count(*) filter (where p.row_index is not null and c.row_index is null) as placed_no_cell
from main.int_page_position p
left join cell c on c.accession = p.accession and c.row_index = p.row_index and c.rn = 1
where p.is_published
group by all order by 1
