-- Slice 7 Part 2 Task 4: the value before that int_position_value_before states for a published position and field equals the one
-- int_correction_value_before gives a correction on the same position and field (the field from int_correction_target). The case
-- folder hands the first to an agent; int_correction_screen compares a new correction's expected_value with the second, so a
-- difference would make every correction written from the case folder fail expected_value_differs. Compared: targets that are
-- published positions (int_row_corrected.is_published) and whose field a warehouse correction may set (seed correction_field: the
-- store_pattern admits 'warehouse', step filed, converted, reading_input or companion), the fields int_position_value_before states.
-- A target of another field (2026-12-18: 8 targets of fair_value_currency, a field only agent_investigate_rules sets) has no row
-- there by definition and is not compared. Task 7 fix round 1 (2026-12-19): the field set follows the model's, which now also needs a
-- layer field; principal_fx_status (202 targets on 2026-12-18) has none, and both models had stated the dollar principal under it, so
-- the two agreed on a wrong value. Those targets are no longer compared (the model gives them no row). One row per correction target
-- that differs. Ceiling 0, error.
-- Owner ruling 2026-12-21 (account item 22): int_correction_value_before now states no value (null) for those targets, the same as
-- int_position_value_before (no row), so they are compared again: the layer-field condition of Task 7 is removed and both sides must
-- be null for them.
with warehouse_field as (
    select distinct correction_field
    from {{ ref('correction_field') }}
    where regexp_full_match('warehouse', store_pattern) and step in ('filed', 'converted', 'reading_input', 'companion')
)

select
    c.correction_id
    , c.accession
    , c.context_id
    , t.field
    , c.value_before as correction_value_before
    , p.value_before as position_value_before
from {{ ref('int_correction_value_before') }} c
join {{ ref('int_correction_target') }} t
    on t.correction_id = c.correction_id and t.accession = c.accession and t.context_id = c.context_id
join warehouse_field w on w.correction_field = t.field
join {{ ref('int_row_corrected') }} r on r.accession = c.accession and r.context_id = c.context_id and r.is_published
left join {{ ref('int_position_value_before') }} p
    on p.accession = c.accession and p.context_id = c.context_id and p.correction_field = t.field
where c.value_before is distinct from p.value_before
