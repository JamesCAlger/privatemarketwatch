-- Totals slice T11: cmp_block has exactly one row per determined block of int_block_check (membership_status
-- determined), keyed by block_id, and no other row. Error, ceiling 0: a block counted twice or lost would make the
-- production-side comparison count wrong.
with expected as (
    select block_id, count(*) as n from {{ ref('int_block_check') }} where membership_status = 'determined' group by 1
)
, actual as (
    select block_id, count(*) as n from {{ ref('cmp_block') }} group by 1
)
select coalesce(e.block_id, a.block_id) as block_id, e.n as expected_rows, a.n as actual_rows
from expected e
full join actual a on a.block_id = e.block_id
where e.n is distinct from 1 or a.n is distinct from 1
