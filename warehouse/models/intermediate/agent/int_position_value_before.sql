-- Slice 7 Part 2 Task 4 (2026-12-18; plan decision 6): the value before for every published position and every field a warehouse
-- correction may set, stated the way int_correction_value_before states it for a correction target. One row per (accession,
-- context_id, correction_field): every published position (int_row_corrected.is_published) crossed with every correction_field of seed
-- correction_field whose store_pattern admits the store 'warehouse' and whose step is filed, converted, reading_input or companion.
-- The case folder copies it, so an agent writes expected_value from it instead of guessing; int_correction_screen compares a new
-- correction's expected_value with int_correction_value_before, and tests/int_position_value_before_equals_correction.sql shows the two
-- agree on every correction target that is a published position.
--
-- value_before  macro value_before_text over the same base rows as int_correction_value_before: '(empty)' where nothing is read, null
--               where the context has no source row. A published context that is not a filed position and is no correction target
--               has no base row (int_correction_value_before_read reads correction targets only): '(empty)'.
-- Kind agent: it feeds no published value; it is material for the case folder.
with field as (
    select correction_field, nullif(layer_field, '') as layer_field, step, nullif(companion_of, '') as companion_of
    from {{ ref('correction_field') }}
    where regexp_full_match('warehouse', store_pattern) and step in ('filed', 'converted', 'reading_input', 'companion')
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

select
    p.accession
    , p.context_id
    , p.cik
    , p.report_date
    , f.correction_field
    , case when s.accession is null then null else {{ value_before_text('f.layer_field', 'n') }} end as value_before
from position p
cross join field f
left join {{ ref('int_source_row') }} s on s.accession = p.accession and s.context_id = p.context_id
left join base n
    on n.accession = p.accession and n.context_id = p.context_id
    and n.field = case when f.step = 'companion' then f.companion_of
                       when f.layer_field = 'rate_kind' then 'interest_rate' else f.layer_field end
