-- Slice 7 Part 2 Task 7 fix round 1 (2026-12-19): int_position_value_before states a value only for a correction_field whose seed row
-- names a layer field. A field whose every warehouse row of seed correction_field has an empty layer_field (principal_fx_status) holds
-- no value of this layer; before the fix the model stated the dollar principal under it for every position (63,784 rows). One row per
-- field that breaks this. Ceiling 0, error.
with layered as (
    select distinct correction_field
    from {{ ref('correction_field') }}
    where regexp_full_match('warehouse', store_pattern) and step in ('filed', 'converted', 'reading_input', 'companion')
        and layer_field <> ''
)

select p.correction_field, count(*) as n_rows
from {{ ref('int_position_value_before') }} p
anti join layered l on l.correction_field = p.correction_field
group by 1
