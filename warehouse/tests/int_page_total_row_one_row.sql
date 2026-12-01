-- Totals slice T3: one row per printed row of int_page_total_row, keyed (accession, schedule_seq, table_index,
-- row_index); and every row of status aggregate carries its int_aggregate row (level and block_key). Error, ceiling 0.
select accession, schedule_seq, table_index, row_index, 'printed row listed twice' as problem
from {{ ref('int_page_total_row') }}
group by 1, 2, 3, 4 having count(*) > 1
union all
select accession, schedule_seq, table_index, row_index, 'aggregate row without its int_aggregate row'
from {{ ref('int_page_total_row') }}
where status = 'aggregate' and (level is null or block_key is null)
