-- The value each amount, rate, currency, rate kind or date correction would replace: the warehouse's reading before any
-- correction (slice 7). One row per correction target (correction_id, accession, context_id). value_before is text,
-- '(empty)' where nothing is read, null where the target context has no source row at all (a warehouse correction there is
-- rejected: nothing states what it replaces) and null where the target's field names no layer field (principal_fx_status:
-- this layer holds no such value; owner ruling 2026-12-21). Names, classes and industries are compared in their own models, which hold the
-- value before.
--
-- Which reading: the value before any correction. At step reading_input it is the warehouse's reading of the rate (the
-- value int_correction_application reports as value_before), so expected_value is written the way that model shows it, not
-- the printed rate. A copied correction is never compared.
--
-- Where it is read: a filed position has its rows in int_field_normalised. A target context that is not a filed position has
-- none: int_correction_value_before_read reads it with the macros of int_field_reread's run 'raw' (not int_field_reread itself:
-- it depends on int_row_corrected, which depends on int_correction_screen, which reads this model, a loop). int_field_normalised,
-- int_source_row and that model have no correction model above them. tests/int_correction_value_before_equals_application.sql
-- shows the value equals int_correction_application's value_before wherever a correction is applied or a no_op at these steps.
-- Slice 7 Part 2 Task 4 (2026-12-18): the text of the value is macro value_before_text, shared with int_position_value_before
-- (the value before for every published position and field; tests/int_position_value_before_equals_correction.sql).
with target as (
    select t.correction_id, t.store, t.accession, t.context_id, t.field, t.layer_field, t.step
    from {{ ref('int_correction_target') }} t
    where t.context_id is not null and t.step in ('filed', 'converted', 'reading_input', 'companion')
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

select
    t.correction_id
    , t.accession
    , t.context_id
    -- owner ruling 2026-12-21 (slice 7 Part 2 account item 22): a target whose field names no layer field (principal_fx_status, 202
    -- targets on 2026-12-20) holds no value of this layer, so none is stated (before, macro value_before_text fell to its last
    -- branch and stated the dollar principal); int_position_value_before gives such a field no row, by the same rule
    , case when s.accession is null or coalesce(t.layer_field, '') = '' then null
           else {{ value_before_text('t.layer_field', 'n') }} end as value_before
from target t
left join {{ ref('correction_field') }} m
    on m.correction_field = t.field and regexp_full_match(t.store, m.store_pattern)
left join {{ ref('int_source_row') }} s on s.accession = t.accession and s.context_id = t.context_id
left join base n
    on n.accession = t.accession and n.context_id = t.context_id
    and n.field = case when t.step = 'companion' then m.companion_of
                       when t.layer_field = 'rate_kind' then 'interest_rate' else t.layer_field end
