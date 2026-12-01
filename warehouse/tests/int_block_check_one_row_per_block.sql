-- Totals slice T6: int_block_check has one row per int_block row and no other row. Error, ceiling 0 (an invariant: a block
-- checked twice would give two findings, a block left out would hide one).
select accession, row_index, 'block checked twice' as problem
from {{ ref('int_block_check') }} group by 1, 2 having count(*) > 1
union all
select b.accession, b.row_index, 'block not checked'
from {{ ref('int_block') }} b
anti join {{ ref('int_block_check') }} c on c.accession = b.accession and c.row_index = b.row_index
union all
select c.accession, c.row_index, 'check of no block'
from {{ ref('int_block_check') }} c
anti join {{ ref('int_block') }} b on b.accession = c.accession and b.row_index = c.row_index
