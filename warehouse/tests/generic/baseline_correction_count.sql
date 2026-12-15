{#- Baseline (slice 5 Task 3): the rows of a correction model that match one key, against a ceiling. One test per key,
    so a rise in one count cannot hide behind a fall in another. column is the model's column (or a SQL expression)
    whose value is compared with key; the ceiling is var(ceiling_var)[key]. Used for int_correction_application
    (outcome|reason), int_row_corrected (row_reason) and int_correction_target (key resolution, several targets).
    Slice 6 S7 (2026-12-15): PINNED (macro pin_config, which keeps the tag baseline_ceiling): corrections bookkeeping, not a
    ledger finding (corrections deferred, failed or rejected are findings through int_correction_not_applied_finding); the
    count must equal the recorded number in either direction. Reasons in var pin_reason. -#}
{% test baseline_correction_count(model, column, key, ceiling_var) %}
{{ config(**pin_config(var(ceiling_var)[key])) }}
select *
from {{ model }}
where {{ column }} = '{{ key }}'
{% endtest %}
