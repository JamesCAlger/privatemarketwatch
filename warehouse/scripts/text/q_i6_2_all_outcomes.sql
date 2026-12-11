-- Slice I task I6: every outcome|reason of int_correction_application with its count (var correction_outcome_max; the change in
-- deferred|field_not_held and no_op|reproduced_by_read). Read only.
select outcome || '|' || coalesce(reason, '') as outcome_key, count(*) as targets
from int_correction_application
group by all
order by outcome_key
