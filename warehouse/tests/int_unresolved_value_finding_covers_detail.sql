-- Slice 6 S5 (2026-12-14; spec 2.8): every row of int_unresolved_value_detail is in exactly one finding of
-- int_unresolved_value_finding (same fund, field and reason), each finding counts exactly its detail positions, and the detail has
-- one row per position and field. Returns one row per problem. Ceiling 0, error.
select 'detail row in no finding or in two' as problem, d.cik, d.field, d.reason_id, d.accession, d.context_id
from {{ ref('int_unresolved_value_detail') }} d
left join {{ ref('int_unresolved_value_finding') }} f on f.cik = d.cik and f.field = d.field and f.reason_id = d.reason_id
group by d.cik, d.field, d.reason_id, d.accession, d.context_id
having count(f.finding_id) <> 1
union all
select 'finding positions differ from its detail', f.cik, f.field, f.reason_id, null, null
from {{ ref('int_unresolved_value_finding') }} f
left join {{ ref('int_unresolved_value_detail') }} d on d.cik = f.cik and d.field = f.field and d.reason_id = f.reason_id
group by f.cik, f.field, f.reason_id, f.positions
having count(distinct d.accession || '|' || d.context_id) <> f.positions
union all
select 'detail row twice', cik, field, null, accession, context_id
from {{ ref('int_unresolved_value_detail') }}
group by cik, field, accession, context_id
having count(*) > 1
