-- Baseline (spec D5): contexts whose role could not be decided. They are left out of the published set.
-- Slice 6 S7 (2026-12-15): PINNED (macro pin_config): fails when the count differs from the recorded number in either direction; reason in var pin_reason.
{{ config(**pin_config(var('baseline_max')['int_source_row_unresolved'])) }}
select accession, context_id, cik, report_date, role_rule, reason
from {{ ref('int_source_row') }}
where role = 'unresolved'
