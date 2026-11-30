-- Totals slice T2 baseline: aggregates whose fair-value facts carry two numbers at the same precision (no value taken,
-- status conflict). Measured 2026-11-30: 0 (scripts/totals/q_t2_4_precision.sql). Ceiling
-- baseline_max.int_aggregate_fair_value_conflict.
{{ config(severity='error', warn_if='>0', error_if='>' ~ var('baseline_max')['int_aggregate_fair_value_conflict']) }}
select accession, context_id, cik, report_date, level
from {{ ref('int_aggregate') }}
where fair_value_status = 'conflict'
