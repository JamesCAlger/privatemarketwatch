-- Totals slice T5: a twin (int_aggregate.twin_of, one amount under two class member names) is never its own block: no
-- block's context is a twin. Error, ceiling 0.
select b.accession, b.row_index, b.context_id, a.twin_of
from {{ ref('int_block') }} b
join {{ ref('int_aggregate') }} a on a.accession = b.accession and a.context_id = b.context_id
where a.twin_of is not null
