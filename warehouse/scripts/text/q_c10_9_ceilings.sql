-- C10: the slice 5 ceilings that move (int_correction_application, outcome|reason over all corrections). Old values (bf1d90f6): applied| 1,765; no_op|reproduced_by_read 549;
-- no_op|already_absent 9; deferred|field_not_held 1,710; rejected|target_not_position 2.
select outcome || '|' || coalesce(reason, '') as outcome_key, count(*) n
from int_correction_application
group by all order by 1
