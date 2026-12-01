-- Totals slice T5: a member appears at most once in one block, and every member row belongs to a block of int_block
-- that is not a printed line. Error, ceiling 0 (an invariant: a member listed twice would be summed twice).
select accession, row_index, member_context_id, 'member listed twice in one block' as problem
from {{ ref('int_block_member') }} group by 1, 2, 3 having count(*) > 1
union all
select m.accession, m.row_index, m.member_context_id, 'member of no block, or of a printed line'
from {{ ref('int_block_member') }} m
anti join {{ ref('int_block') }} b
    on b.accession = m.accession and b.row_index = m.row_index and b.membership_status <> 'line_item'
