-- Slice 6 S5 (2026-12-15; plan S5 "corrections not applied", spec 2.4): one row per correction and target (the grain of
-- int_correction_application) whose outcome is deferred, failed or rejected. The rows behind int_correction_not_applied_finding.
--   group_id      the outcome (deferred, failed, rejected; seed check_group, check correction_not_applied)
--   store, reason the correction store and the outcome's reason, as int_correction_application gives them (finding keys)
--   correction_id the correction (from the correction store it was loaded from)
--   position_fair_value  the warehouse's own final fair value of the target (int_observation) where the target is a published
--                 position; null where it is not (a rejected target_not_position, an unpublished or non-position context)
--   fair_value    position_fair_value on the FIRST row of each target within its finding (cik, store, outcome, reason), null on the
--                 others, so that the finding's size counts a position once when several corrections target it (spec 2.6: a
--                 correction that did not apply takes the fair value of the position it targets)
-- The corrections come from production's correction stores; that is their source (int_correction_target is the accepted key bridge).
-- This model reads only what int_correction_application already carries (ids, store, outcome, reason, target keys, field) and the
-- warehouse's own final values (int_observation). It reads no production value, id or file beyond that.
with app as (
    select correction_id, store, kind as correction_kind, cik, accession, context_id, report_date, field, field_row, step, outcome
        , reason
    from {{ ref('int_correction_application') }}
    where outcome in ('deferred', 'failed', 'rejected')
)

select
    a.accession
    , a.context_id
    , a.cik
    , a.report_date
    , a.store
    , a.outcome as group_id
    , a.reason
    , a.correction_id
    , a.correction_kind
    , a.field
    , a.field_row
    , a.step
    , o.fair_value as position_fair_value
    , case when row_number() over (partition by a.cik, a.store, a.outcome, a.reason, a.accession, a.context_id
                                   order by a.correction_id) = 1 then o.fair_value end as fair_value
    , a.outcome || ' ' || coalesce(a.reason, '') || ' | ' || a.store || ' ' || a.correction_id || ' | ' || coalesce(a.field, '')
      || ' | ' || coalesce(a.accession, '') || ' ' || coalesce(a.context_id, '') as example
from app a
left join {{ ref('int_observation') }} o on o.accession = a.accession and o.context_id = a.context_id
