-- Text slice C task C9: one candidate per position and field (so one per position, rule and field, and no two rules compete for one value
-- in int_field_classed); every rule key and field of a candidate is a row of class_value_rule; int_field_classed has one row per position
-- and field. Error, ceiling 0.
select accession, context_id, field, 'two candidates for one position and field' as problem
from {{ ref('int_class_value_candidate') }}
group by accession, context_id, field
having count(*) > 1

union all
select k.accession, k.context_id, k.field, 'rule key and field not in class_value_rule' as problem
from {{ ref('int_class_value_candidate') }} k
anti join {{ ref('class_value_rule') }} r on r.rule_key = k.rule and r.field = k.field

union all
select accession, context_id, field, 'two rows in int_field_classed' as problem
from {{ ref('int_field_classed') }}
group by accession, context_id, field
having count(*) > 1
