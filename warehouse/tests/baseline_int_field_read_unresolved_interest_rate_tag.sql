-- Baseline (spec section 7, D5; slice 4 Task 2): position rows whose interest_rate_tag could not be decided (two different values,
-- one number in two units, or a fact with no value). The value is left empty. Ceiling int_field_read_unresolved_interest_rate_tag.
-- Slice 6 S7 (2026-12-15): PINNED (macro pin_config): fails when the count differs from the recorded number in either direction; reason in var pin_reason.
{{ config(**pin_config(var('baseline_max')['int_field_read_unresolved_interest_rate_tag'])) }}
select accession, context_id, cik, report_date, reason, fact_count, read_rule_id
from {{ ref('int_field_read') }}
where field = 'interest_rate_tag' and status = 'unresolved'
