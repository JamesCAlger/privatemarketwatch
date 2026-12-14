-- Slice 6 S6 (2026-12-14; plan S6, check "cash plus PIK not equal to all-in"): the legs check of int_rate_legs_check (macro
-- rate_legs_failures, the same code) run on the FINAL values: int_observation_field rows whose status class is has_value (a value a
-- rule, a correction, a signed class rule or a reading rule gave). One row per published position where the all-in rate, the cash leg
-- and the PIK rate all hold a value and the cash leg plus the PIK rate is not the all-in rate within var rate_legs_tolerance. Group
-- legs_do_not_add (seed check_group). The rows behind int_rate_legs_finding_draft. Reads the warehouse's own final values only.
with failed as (
    {{ rate_legs_failures(ref('int_observation_field'), 'value_num', "status_class = 'has_value'") }}
)

select
    l.accession
    , l.context_id
    , l.cik
    , l.report_date
    , 'legs_do_not_add' as group_id
    , l.all_in
    , l.cash
    , l.pik
    , l.difference
    , o.fair_value
    , 'all-in ' || cast(l.all_in as varchar) || ' cash ' || cast(l.cash as varchar) || ' PIK ' || cast(l.pik as varchar) || ' | '
      || l.accession || ' ' || l.context_id as example
from failed l
join {{ ref('int_observation') }} o on o.accession = l.accession and o.context_id = l.context_id
