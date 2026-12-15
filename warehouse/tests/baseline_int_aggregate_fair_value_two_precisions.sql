-- Totals slice T2 baseline (ruling R4): aggregates whose fair-value facts carry two numbers at different precision; the
-- finer is taken, the other kept in fair_value_other. Measured 2026-11-30: 45, one fund, 29 affiliation subtotals and
-- 16 fund totals, decimals -5 taken and -6 kept (scripts/totals/q_t2_4_precision.sql, q_t2_4b_other_decimals.sql).
-- Ceiling baseline_max.int_aggregate_fair_value_two_precisions.
-- Slice 6 S7 (2026-12-15): PINNED (macro pin_config): fails when the count differs from the recorded number in either direction; reason in var pin_reason.
{{ config(**pin_config(var('baseline_max')['int_aggregate_fair_value_two_precisions'])) }}
select accession, context_id, cik, report_date, level, fair_value, fair_value_other
from {{ ref('int_aggregate') }}
where fair_value_status = 'finer_precision'
