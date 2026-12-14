-- Baseline: every holdings row of a filing should carry the same form type and report date.
-- Slice 6 S7 (2026-12-15): PINNED (macro pin_config): fails when the count differs from the recorded number in either direction; reason in var pin_reason.
{{ config(**pin_config(var('baseline_max')['filing_single_form_type'])) }}
select
    accession_number,
    count(distinct form_type)   as form_types,
    count(distinct report_date) as report_dates
from {{ ref('stg_holdings') }}
group by 1
having count(distinct form_type) > 1 or count(distinct report_date) > 1
