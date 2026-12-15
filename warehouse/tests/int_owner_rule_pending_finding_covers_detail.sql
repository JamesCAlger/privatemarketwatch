-- Slice 6 S10a (2026-12-14; spec 2.8): every row of int_owner_rule_pending_detail is in exactly one finding of
-- int_owner_rule_pending_finding (same fund and rule key), each finding counts exactly its detail positions, the detail has one row
-- per position, field and key, and no finding names a signed key. Returns one row per problem. Ceiling 0, error.
select 'detail row in no finding or in two' as problem, d.cik, d.rule_key, d.field, d.accession, d.context_id
from {{ ref('int_owner_rule_pending_detail') }} d
left join {{ ref('int_owner_rule_pending_finding') }} f on f.cik = d.cik and f.rule_key = d.rule_key
group by d.cik, d.rule_key, d.field, d.accession, d.context_id
having count(f.finding_id) <> 1
union all
select 'finding positions differ from its detail', f.cik, f.rule_key, null, null, null
from {{ ref('int_owner_rule_pending_finding') }} f
left join {{ ref('int_owner_rule_pending_detail') }} d on d.cik = f.cik and d.rule_key = f.rule_key
group by f.cik, f.rule_key, f.positions
having count(distinct d.accession || '|' || d.context_id) <> f.positions
union all
select 'detail row twice', cik, rule_key, field, accession, context_id
from {{ ref('int_owner_rule_pending_detail') }}
group by cik, rule_key, field, accession, context_id
having count(*) > 1
union all
select 'finding names a signed key', f.cik, f.rule_key, null, null, null
from {{ ref('int_owner_rule_pending_finding') }} f
semi join {{ ref('class_value_rule_signed') }} s on s.rule_key = f.rule_key
