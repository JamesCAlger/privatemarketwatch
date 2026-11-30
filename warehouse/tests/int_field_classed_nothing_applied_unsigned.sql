-- Text slice C task C9: no class-dependent candidate is applied without the owner's signature. Error, ceiling 0. Fails on: a row applied
-- whose rule key is not in class_value_rule_signed; a row applied with no candidate rule; a row with a candidate whose value is not the
-- candidate's value_after where applied, or not the corrected value where not applied.
with signed as (select distinct rule_key from {{ ref('class_value_rule_signed') }} where rule_key is not null)

select c.accession, c.context_id, c.field, c.rule, c.applied, 'applied without a signed rule' as problem
from {{ ref('int_field_classed') }} c
where c.applied and (c.rule is null or c.rule not in (select rule_key from signed))

union all
select c.accession, c.context_id, c.field, c.rule, c.applied, 'value is not the candidate value or the corrected value' as problem
from {{ ref('int_field_classed') }} c
join {{ ref('int_class_value_candidate') }} k on k.accession = c.accession and k.context_id = c.context_id and k.field = c.field
where (c.applied and c.value is distinct from k.value_after) or (not c.applied and c.value is distinct from c.value_before)
