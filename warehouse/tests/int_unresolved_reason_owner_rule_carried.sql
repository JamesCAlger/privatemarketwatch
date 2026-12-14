-- Slice 6 S4/S10a (2026-12-14): a value given owner_rule_pending is left out of int_unresolved_value_detail and carried by
-- int_owner_rule_pending_detail instead, so it must be there: the same position with a candidate of an unsigned key on the same field
-- (the rate kind follows interest_rate). And no value of int_unresolved_value_detail is a position and rate field the pending detail
-- also holds (no position counted twice). Returns one row per problem. Ceiling 0, error.
with owner_value as (
    select accession, context_id, field
        , case when field = 'interest_rate_kind' then 'interest_rate' else field end as candidate_field
    from {{ ref('int_unresolved_reason') }}
    where reason_id = 'owner_rule_pending'
)

, pending as (
    select distinct accession, context_id, field from {{ ref('int_owner_rule_pending_detail') }}
)

select 'owner_rule_pending value not carried by the pending rule detail' as problem, o.accession, o.context_id, o.field
from owner_value o
anti join pending p on p.accession = o.accession and p.context_id = o.context_id and p.field = o.candidate_field
union all
select 'value in both finding models', d.accession, d.context_id, d.field
from {{ ref('int_unresolved_value_detail') }} d
semi join pending p
    on p.accession = d.accession and p.context_id = d.context_id
    and p.field = case when d.field = 'interest_rate_kind' then 'interest_rate' else d.field end
