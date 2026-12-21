-- Slice 7 Part 2 Task 7 fix round 1 (2026-12-19): int_position_value_before states a value only for a correction_field whose seed row
-- names a layer field. A field whose every warehouse row of seed correction_field has an empty layer_field (principal_fx_status) holds
-- no value of this layer; before the fix the model stated the dollar principal under it for every position (63,784 rows). One row per
-- field that breaks this. Ceiling 0, error.
-- Widened by the owner's ruling of 2026-12-21 (account item 22): int_correction_value_before states no value either (value_before
-- null) for a correction target whose field names no layer field (int_correction_target.layer_field empty); before the ruling it
-- stated the dollar principal for the 202 principal_fx_status targets. One more row per such field that holds a value there.
with layered as (
    select distinct correction_field
    from {{ ref('correction_field') }}
    where regexp_full_match('warehouse', store_pattern) and step in ('filed', 'converted', 'reading_input', 'companion')
        and layer_field <> ''
)

select 'int_position_value_before' as model, p.correction_field, count(*) as n_rows
from {{ ref('int_position_value_before') }} p
anti join layered l on l.correction_field = p.correction_field
group by 1, 2

union all

select 'int_correction_value_before' as model, t.field as correction_field, count(*) as n_rows
from {{ ref('int_correction_value_before') }} c
join {{ ref('int_correction_target') }} t
    on t.correction_id = c.correction_id and t.accession = c.accession and t.context_id = c.context_id
where coalesce(t.layer_field, '') = '' and c.value_before is not null
group by 1, 2
