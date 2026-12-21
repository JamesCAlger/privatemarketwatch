-- int_correction_value_before.value_before is not null on every correction target whose field names a layer field
-- (int_correction_target.layer_field not empty). It replaced the generic not_null on value_before on 2026-12-21: the owner's ruling
-- of that day (slice 7 Part 2 account item 22) nulls value_before for a target whose field names no layer field (principal_fx_status,
-- 202 targets), and tests/int_position_value_before_fields_have_a_layer_field.sql requires that null. Every other target is held to
-- not null exactly as before. One row per target that breaks it. Ceiling 0, error.
select c.correction_id, c.accession, c.context_id, t.field, t.layer_field
from {{ ref('int_correction_value_before') }} c
join {{ ref('int_correction_target') }} t
    on t.correction_id = c.correction_id and t.accession = c.accession and t.context_id = c.context_id
where c.value_before is null and coalesce(t.layer_field, '') <> ''

union all

-- a row with no target behind it cannot be judged by the rule above: it must not be null either
select c.correction_id, c.accession, c.context_id, null, null
from {{ ref('int_correction_value_before') }} c
anti join {{ ref('int_correction_target') }} t
    on t.correction_id = c.correction_id and t.accession = c.accession and t.context_id = c.context_id
where c.value_before is null
