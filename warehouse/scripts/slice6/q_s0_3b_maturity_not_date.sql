-- Slice 6 S0 item 3b: maturity cells of published positions that are not shaped as a date: what they hold.
with mcol as (
    select accession, table_index, column_index
    from main.int_page_column
    where regexp_matches(lower(coalesce(header_text, '') || ' ' || coalesce(sub_header_text, '')), 'maturity')
)
select p.cik, c.shape, regexp_replace(c.text, '[0-9]', '9', 'g') as text_pattern, count(*) as n, any_value(c.text) as example
from main.int_page_position p
join main.int_page_cell_column c on c.accession = p.accession and c.row_index = p.row_index
join mcol m on m.accession = c.accession and m.table_index = c.table_index and m.column_index = c.column_index
where p.is_published and c.shape <> 'date'
group by all order by 1, n desc
