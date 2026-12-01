-- Totals slice T5: int_block has one row per printed total row of status aggregate whose aggregate is not a twin
-- (int_page_total_row), and no other row. Error, ceiling 0 (an invariant: a block listed twice would be summed twice).
with expected as (
    select accession, row_index from {{ ref('int_page_total_row') }} where status = 'aggregate' and twin_of is null
)
select accession, row_index, 'block listed twice' as problem
from {{ ref('int_block') }} group by 1, 2 having count(*) > 1
union all
select e.accession, e.row_index, 'total row with no block'
from expected e anti join {{ ref('int_block') }} b on b.accession = e.accession and b.row_index = e.row_index
union all
select b.accession, b.row_index, 'block that is no aggregate total row, or a twin'
from {{ ref('int_block') }} b anti join expected e on e.accession = b.accession and e.row_index = b.row_index
