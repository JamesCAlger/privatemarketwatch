-- Slice 6 S6 (2026-12-14; plan S6, check "rate outside 0 to 40"): one row per published position and rate field whose final value is
-- below var check_rate_min or above its upper bound (percent): var check_spread_max (15, production's spread bound, owner checkpoint 2,
-- 2026-12-15) for the spread, var check_rate_max (40) for the all-in rate, the cash leg and the PIK rate. Final values:
-- int_observation_field rows whose status class is has_value. Group rate_outside_bounds (seed check_group).
-- The rows behind int_rate_bound_finding. Reads the warehouse's own final values only.
with v as (
    select accession, context_id, cik, report_date, field, value_num
    from {{ ref('int_observation_field') }}
    where field in ('interest_rate', 'interest_rate_cash', 'pik_rate', 'spread') and status_class = 'has_value'
      and (value_num < {{ var('check_rate_min') }}
           or value_num > case when field = 'spread' then {{ var('check_spread_max') }} else {{ var('check_rate_max') }} end)
)

select
    v.accession
    , v.context_id
    , v.cik
    , v.report_date
    , v.field
    , 'rate_outside_bounds' as group_id
    , v.value_num as value
    , o.fair_value
    , v.field || ' = ' || cast(v.value_num as varchar) || ' | ' || v.accession || ' ' || v.context_id as example
from v
join {{ ref('int_observation') }} o on o.accession = v.accession and o.context_id = v.context_id
