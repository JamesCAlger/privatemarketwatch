{#- Baseline (spec section 7, D5): amount fields of int_field_normalised left unresolved, for one field and one reason.
    One test per pair, so a rise in one cannot hide behind a fall in another. Ceiling
    var('baseline_max')['int_field_normalised_unresolved_<field>_<reason>'].
    Slice 6 S7 (2026-12-15): PINNED (macro pin_config): the count must equal the recorded number in either direction.
    int_field_normalised is an intermediate reader: the final values are int_observation_field, and the values still
    unresolved there are ledger findings (int_unresolved_value_finding, int_owner_rule_pending_finding). Each pin's reason
    is in var pin_reason. Two pairs were deleted as covered (docs/s7_s8_built.md). -#}
{% test baseline_normalised_unresolved(model, field, reason) %}
{{ config(**pin_config(var('baseline_max')['int_field_normalised_unresolved_' ~ field ~ '_' ~ reason])) }}
select accession, context_id, cik, report_date, field, reason, value_filed, rule_id
from {{ model }}
where status = 'unresolved' and field = '{{ field }}' and reason = '{{ reason }}'
{% endtest %}
