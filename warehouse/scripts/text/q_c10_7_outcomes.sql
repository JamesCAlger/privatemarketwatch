-- C10: outcomes of the 232 class corrections (int_correction_class, and as int_correction_application takes them), by field, store, fund, outcome and reason.
select a.field, a.store, a.cik, a.outcome, coalesce(a.reason, '') reason, count(*) n
from int_correction_application a
where a.step = 'class'
group by all order by 1, 2, 3, 4, 5
