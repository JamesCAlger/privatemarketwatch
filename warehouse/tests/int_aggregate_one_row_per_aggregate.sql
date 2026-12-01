-- Totals slice T2 (invariant, error): int_aggregate has exactly one row per (accession, context_id), and every aggregate
-- of int_source_row has one; no row of int_aggregate is for a context that is not aggregate.
select accession, context_id, 'duplicate' as problem
from {{ ref('int_aggregate') }}
group by 1, 2
having count(*) > 1
union all
select s.accession, s.context_id, 'aggregate without a row'
from {{ ref('int_source_row') }} s
where s.role = 'aggregate'
  and not exists (select 1 from {{ ref('int_aggregate') }} a where a.accession = s.accession and a.context_id = s.context_id)
union all
select a.accession, a.context_id, 'row for a context that is not aggregate'
from {{ ref('int_aggregate') }} a
where not exists (
    select 1 from {{ ref('int_source_row') }} s
    where s.accession = a.accession and s.context_id = a.context_id and s.role = 'aggregate'
)
