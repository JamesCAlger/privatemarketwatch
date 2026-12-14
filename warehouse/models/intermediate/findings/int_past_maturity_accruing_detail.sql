-- Slice 6 S6 (2026-12-14; owner ruling after S1 to S3: past-dated maturities are kept as printed, and a finding is raised on the ones
-- that are accruing): one row per published position whose final maturity date is before its report date and whose non-accrual status
-- is accruing (int_observation). A month-precision maturity is stored at the month's end, so a loan maturing in the report month is
-- not here. Group maturity_before_report_date (seed check_group). The rows behind int_past_maturity_accruing_finding_draft. Reads the
-- warehouse's own final values only.
select
    accession
    , context_id
    , cik
    , report_date
    , 'maturity_before_report_date' as group_id
    , maturity_date
    , maturity_precision
    , nonaccrual_status
    , fair_value
    , cost
    , 'matures ' || cast(maturity_date as varchar) || ' (' || coalesce(maturity_precision, '-') || '), accruing | '
      || coalesce(issuer, '') || ' | ' || coalesce(instrument_text, '') || ' | ' || accession || ' ' || context_id as example
from {{ ref('int_observation') }}
where maturity_date < report_date and nonaccrual_status = 'accruing'
