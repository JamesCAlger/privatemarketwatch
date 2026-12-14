-- Totals slice T2 baseline: aggregates whose level the row does not state (int_aggregate.level unknown). Measured
-- 2026-11-30: 47, all the rule 5 cash bucket of one fund (scripts/totals/q_t2_5_unknown_and_checks.sql). Ceiling
-- baseline_max.int_aggregate_level_unknown. A rise is a new label kind with no level rule: look at it.
-- Slice 6 S7 (2026-12-15): PINNED (macro pin_config): fails when the count differs from the recorded number in either direction; reason in var pin_reason.
{{ config(**pin_config(var('baseline_max')['int_aggregate_level_unknown'])) }}
select accession, context_id, cik, report_date, role_rule, label_kind, label_text
from {{ ref('int_aggregate') }}
where level = 'unknown'
