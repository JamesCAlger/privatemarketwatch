-- Baseline (slice 4 Task 3): a maturity date, taken as filed, before the position's report date. Counted and listed,
-- not changed. Ceiling int_field_normalised_maturity_before_report_date.
-- Slice 6 S7 (2026-12-15): PINNED (macro pin_config): fails when the count differs from the recorded number in either direction; reason in var pin_reason.
{{ config(**pin_config(var('baseline_max')['int_field_normalised_maturity_before_report_date'])) }}
select accession, context_id, cik, report_date, value_date, rule_id
from {{ ref('int_field_normalised') }}
where field = 'maturity_date' and status = 'normalised' and value_date < report_date
