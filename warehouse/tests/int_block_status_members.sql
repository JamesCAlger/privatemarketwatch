-- Totals slice T5: every determined block has at least one member; a printed line and a block with no membership have
-- none; the counts on int_block equal the member rows. Error, ceiling 0 (an invariant of the status rule).
with m as (select accession, row_index, count(*) as n from {{ ref('int_block_member') }} group by 1, 2)
select b.accession, b.row_index, b.membership_status, b.members, coalesce(m.n, 0) as member_rows
from {{ ref('int_block') }} b
left join m on m.accession = b.accession and m.row_index = b.row_index
where (b.membership_status = 'determined' and coalesce(m.n, 0) = 0)
   or (b.membership_status <> 'determined' and coalesce(m.n, 0) > 0)
   or b.members <> coalesce(m.n, 0)
