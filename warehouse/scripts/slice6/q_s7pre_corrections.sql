-- Slice 6, before S7 (2026-12-15): the corrections that did not apply (int_correction_application, outcomes deferred, failed, rejected)
-- per outcome: target rows and corrections, against the rows of int_correction_not_applied_detail (one per correction and target). S0 baseline: deferred 1,352, failed 7, rejected 3. Read-only.
select a.outcome, count(*) as target_rows, count(distinct a.correction_id) as corrections
    , (select count(*) from main.int_correction_not_applied_detail d where d.group_id = a.outcome) as detail_rows
from main.int_correction_application a
where a.outcome in ('deferred', 'failed', 'rejected')
group by a.outcome
order by 1
