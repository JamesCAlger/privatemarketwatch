{#- Baseline (slice 5 Task 3, a stop condition of the brief made a rule): published amount rows whose corrected value
    differs from the normalised value, or whose status a correction moved, for one field, against a ceiling
    var(ceiling_var)[field] set to the measured count. A correction that changes a published fair value, cost or
    principal outside the measured groups fails the build.
    Slice 5 Task 4: also used for the rate fields (ceiling_var corrected_rate_changed_max); a row whose date or kind
    moved counts too (both are null on amount rows, so the amount counts do not move).
    Slice 6 S7 (2026-12-15): PINNED (macro pin_config, which keeps the tag baseline_ceiling): corrections bookkeeping, not a
    ledger finding; the count must equal the recorded number in either direction. Reasons in var pin_reason. -#}
{% test baseline_corrected_amount_changed(model, field, ceiling_var='corrected_amount_changed_max') %}
{{ config(**pin_config(var(ceiling_var)[field])) }}
select f.cik, f.report_date, f.accession, f.context_id, f.field, f.value_normalised, f.value, f.status, f.reason,
    f.correction_id, r.row_reason
from {{ model }} f
join {{ ref('int_row_corrected') }} r on r.accession = f.accession and r.context_id = f.context_id
where r.is_published and f.field = '{{ field }}'
  and (f.value is distinct from f.value_normalised or f.status in ('corrected', 'withdrawn')
       or f.value_date is distinct from f.value_date_normalised or f.rate_kind is distinct from f.rate_kind_normalised)
{% endtest %}
