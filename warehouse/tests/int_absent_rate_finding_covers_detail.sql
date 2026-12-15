-- Slice 6 S5 (2026-12-14; spec 2.8): every row of int_absent_rate_detail is in exactly one finding of int_absent_rate_finding (same
-- fund, field and group), each finding counts exactly its detail positions, every absent rate on a drawn loan is in exactly one group
-- of int_absent_rate_group. Returns one row per problem. Ceiling 0,
-- error.
select 'detail row in no finding or in two' as problem, d.cik, d.field, d.group_id, d.accession, d.context_id
from {{ ref('int_absent_rate_detail') }} d
left join {{ ref('int_absent_rate_finding') }} f on f.cik = d.cik and f.field = d.field and f.group_id = d.group_id
group by d.cik, d.field, d.group_id, d.accession, d.context_id
having count(f.finding_id) <> 1
union all
select 'finding positions differ from its detail', f.cik, f.field, f.group_id, null, null
from {{ ref('int_absent_rate_finding') }} f
left join {{ ref('int_absent_rate_detail') }} d on d.cik = f.cik and d.field = f.field and d.group_id = f.group_id
group by f.cik, f.field, f.group_id, f.positions
having count(distinct d.accession || '|' || d.context_id) <> f.positions
union all
select 'absent rate in no group or in two', cik, field, null, accession, context_id
from {{ ref('int_absent_rate_group') }}
group by cik, field, accession, context_id
having count(*) <> 1 or count(group_id) <> 1
union all
select 'group not in the seed for its field', cik, field, group_id, accession, context_id
from {{ ref('int_absent_rate_group') }}
where rank is null
