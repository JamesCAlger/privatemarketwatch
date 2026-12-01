-- T9: look at the printed rows around the first (smallest span) not_tied block
with nt as (select * from int_block_check where status = 'not_tied' order by row_index limit 1)
select n.accession, n.row_index as block_row, c.row_index, c.cell_index, c.col_start, c.text, c.row_fact_count
from nt n join int_page_cell c on c.accession = n.accession and c.row_index between n.row_index - 6 and n.row_index
order by c.row_index, c.cell_index
