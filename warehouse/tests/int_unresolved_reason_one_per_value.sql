-- Slice 6 S4 (2026-12-14; spec 2.8): every unresolved value of int_observation_field (status_class unresolved) is in
-- int_unresolved_reason exactly once, and int_unresolved_reason holds no other value. Returns one row per problem. Ceiling 0, error.
with value as (
    select accession, context_id, field from {{ ref('int_observation_field') }} where status_class = 'unresolved'
)

, assigned as (
    select accession, context_id, field, count(*) as n from {{ ref('int_unresolved_reason') }} group by all
)

select 'unresolved value with no reason' as problem, v.accession, v.context_id, v.field, null::bigint as n
from value v
anti join assigned a on a.accession = v.accession and a.context_id = v.context_id and a.field = v.field
union all
select 'value with more than one reason', accession, context_id, field, n from assigned where n <> 1
union all
select 'reason on a value that is not unresolved', a.accession, a.context_id, a.field, a.n
from assigned a
anti join value v on v.accession = a.accession and v.context_id = a.context_id and v.field = a.field
