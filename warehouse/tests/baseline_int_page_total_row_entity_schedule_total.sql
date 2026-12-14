-- Totals slice T3 baseline (controller ruling R12): printed total rows of status entity_schedule_total (int_page_total_row). Ceiling
-- baseline_max.int_page_total_row_entity_schedule_total, set to the value measured 2026-11-30 (scripts/totals/q_t3_6_counts.sql; reasons in
-- dbt_project.yml). Warns while above 0, fails above the ceiling. A rise is a new printed total row of this status: look at it.
-- Slice 6 S7 (2026-12-15): PINNED (macro pin_config): fails when the count differs from the recorded number in either direction; reason in var pin_reason.
{{ config(**pin_config(var('baseline_max')['int_page_total_row_entity_schedule_total'])) }}
select accession, cik, report_date, schedule_seq, row_index, context_id, role, role_rule, printed_label, printed_fair_value
from {{ ref('int_page_total_row') }}
where status = 'entity_schedule_total'
