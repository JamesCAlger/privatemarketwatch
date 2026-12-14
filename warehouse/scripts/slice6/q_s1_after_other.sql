-- Slice 6 S1, after the build (2026-12-14): the other counts the design note section 7 predicts. int_text_maturity_read
-- by status and precision (all positions with a printed row); int_field_normalised maturity by status and reason (every
-- filed position); maturity dates before the report date; the outcomes of the maturity corrections; published corrected
-- maturities a correction changed. Read-only.
select 'page_read' as src, status as k1, coalesce(precision, '') as k2, count(*) as n
from main.int_text_maturity_read group by all
union all
select 'normalised', status, coalesce(reason, ''), count(*)
from main.int_field_normalised where field = 'maturity_date' group by all
union all
select 'before_report_date', '', '', count(*)
from main.int_field_normalised where field = 'maturity_date' and value_date < report_date
union all
select 'maturity_correction', outcome, coalesce(reason, ''), count(*)
from main.int_correction_application where field in ('maturity_date', 'maturity_precision') group by all
union all
select 'correction_outcome_all', outcome, coalesce(reason, ''), count(*)
from main.int_correction_application where (outcome = 'applied' and reason is null) or reason = 'equal_to_normalised'
group by all
order by 1, 2, 3
