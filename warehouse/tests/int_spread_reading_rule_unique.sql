-- Slice 6 S4a (2026-12-14): one row per position in each spread reading model. Error, ceiling 0.
select accession, context_id, 'int_spread_printed_total' as model
from {{ ref('int_spread_printed_total') }}
group by accession, context_id
having count(*) > 1
union all
select accession, context_id, 'int_spread_pik_only_absent'
from {{ ref('int_spread_pik_only_absent') }}
group by accession, context_id
having count(*) > 1
