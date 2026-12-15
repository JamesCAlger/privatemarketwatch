-- Slice 6 close (2026-12-15): the printed cells of rows 2100 to 2105 and 2115 to 2118 of one filing's page. Read-only.
select to_json(c)::varchar as cell
from main.int_page_cell c
where c.accession = '0001628280-26-050307' and (c.row_index between 2100 and 2105 or c.row_index between 2115 and 2118)
order by c.row_index
limit 60
