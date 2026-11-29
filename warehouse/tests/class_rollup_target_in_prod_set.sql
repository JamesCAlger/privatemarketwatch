-- Text slice C task C2: every roll-up target with target_status 'value' is a value production holds for that field on a
-- published row (seed class_prod_value, measured by scripts/text/q_c2_1_prod_value_sets.sql; '(empty)' is production's
-- empty). A row with target_status 'undecided' holds no value, a row with 'value' holds one. Returns each row that breaks
-- this. Ceiling 0: a target outside production's measured set could not be compared with production (task C11) and would
-- invent a value production never uses. Being in the set is consistency, not correctness.
select r.rule_id, r.target_field, r.target_value, r.target_status, 'target not in production value set' as problem
from {{ ref('class_rollup') }} r
where r.target_status = 'value'
  and not exists (
      select 1 from {{ ref('class_prod_value') }} p
      where p.field = r.target_field and p.value = r.target_value
  )
union all
select rule_id, target_field, target_value, target_status, 'undecided row holds a value'
from {{ ref('class_rollup') }}
where target_status = 'undecided' and target_value is not null
union all
select rule_id, target_field, target_value, target_status, 'value row holds no value'
from {{ ref('class_rollup') }}
where target_status = 'value' and target_value is null
union all
select rule_id, target_field, target_value, target_status, 'unknown target_status'
from {{ ref('class_rollup') }}
where target_status is null or target_status not in ('value', 'undecided')
