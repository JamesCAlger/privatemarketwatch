-- Text slice C task C2 fix round 1: combinations of int_class_rollup_resolved by is_allowed and rollup_status, and the
-- undecided ones by category and issuer kind. complete = six values; undecided = a rule for every field, one or more
-- undecided; incomplete = a field with no rule.
select 'by status' as part, cast(is_allowed as varchar) as k1, rollup_status as k2, count(*) as combinations
from int_class_rollup_resolved group by all
union all
select 'undecided by category', category, issuer_kind, count(*)
from int_class_rollup_resolved where rollup_status = 'undecided' group by all
order by 1, 2, 3
