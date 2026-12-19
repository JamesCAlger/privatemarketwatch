-- Slice 7 Part 2 Task 4 (2026-12-18; plan decision 6): the value before for every published position and every field a warehouse
-- correction may set, stated the way int_correction_value_before states it for a correction target. One row per (accession,
-- context_id, correction_field): every published position (int_row_corrected.is_published) crossed with every correction_field of seed
-- correction_field whose store_pattern admits the store 'warehouse' and whose step is filed, converted, reading_input or companion.
-- The case folder copies it, so an agent writes expected_value from it instead of guessing; int_correction_screen compares a new
-- correction's expected_value with int_correction_value_before, and tests/int_position_value_before_equals_correction.sql shows the two
-- agree on every correction target that is a published position.
--
-- value_before  macro value_before_text over the same base rows as int_correction_value_before: '(empty)' where the position has base
--               rows but none for the field (as int_correction_value_before states it), null where the context has no source row.
-- No row (fix round 1, 2026-12-18): a published position with no base row at all, that is not a filed position (no row in
--   int_field_normalised) and not yet a correction target (int_correction_value_before_read reads targets only). Its value is not
--   known here: '(empty)' would be wrong, and a correction written from it would be rejected expected_value_differs once the
--   position became a target. No model limited to what is read, outside the correction chain, states it (int_field_reread reads it
--   but depends on int_row_corrected; this model does not read it). For the case folder a missing row means: this field of this
--   position cannot be corrected by a warehouse correction yet. 0 such positions on 2026-12-18 (all 60 published positions with no
--   filed row are correction targets).
-- Kind agent: it feeds no published value; it is material for the case folder.
-- layer_field not empty (Task 7 fix round 1, 2026-12-19): a seed row with no layer field (principal_fx_status) names no value of this
--   layer; without this condition the macro fell to its else branch and stated the dollar principal under principal_fx_status for
--   every position (63,784 of 63,784 rows on 2026-12-18). tests/int_position_value_before_fields_have_a_layer_field.sql holds it.
with field as (
    select correction_field, nullif(layer_field, '') as layer_field, step, nullif(companion_of, '') as companion_of
    from {{ ref('correction_field') }}
    where regexp_full_match('warehouse', store_pattern) and step in ('filed', 'converted', 'reading_input', 'companion')
        and layer_field <> ''
)

, position as (
    select accession, context_id, cik, report_date from {{ ref('int_row_corrected') }} where is_published
)

, base as (
    select n.accession, n.context_id, n.field, n.value, n.currency, n.fx_rate, n.status, n.value_date, n.rate_kind
        , rd.unit as read_unit
    from {{ ref('int_field_normalised') }} n
    left join {{ ref('int_field_read') }} rd
        on rd.accession = n.accession and rd.context_id = n.context_id and rd.field = n.field
    union all
    select accession, context_id, field, value, currency, fx_rate, status, value_date, rate_kind, read_unit
    from {{ ref('int_correction_value_before_read') }}
)

, known as (
    select distinct accession, context_id from base
)

select
    p.accession
    , p.context_id
    , p.cik
    , p.report_date
    , f.correction_field
    , case when s.accession is null then null else {{ value_before_text('f.layer_field', 'n') }} end as value_before
from position p
join known k on k.accession = p.accession and k.context_id = p.context_id
cross join field f
left join {{ ref('int_source_row') }} s on s.accession = p.accession and s.context_id = p.context_id
left join base n
    on n.accession = p.accession and n.context_id = p.context_id
    and n.field = case when f.step = 'companion' then f.companion_of
                       when f.layer_field = 'rate_kind' then 'interest_rate' else f.layer_field end
