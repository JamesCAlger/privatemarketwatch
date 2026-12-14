-- Baseline: fund and report dates where filing selection refused to choose a filing.
-- Slice 6 S7 (2026-12-15): PINNED (macro pin_config): fails when the count differs from the recorded number in either direction; reason in var pin_reason.
{{ config(**pin_config(var('baseline_max')['int_filing_refused'])) }}
select cik, report_date, refusal_reason, candidate_count, measure
from {{ ref('int_filing_selected') }}
where refusal_reason is not null
