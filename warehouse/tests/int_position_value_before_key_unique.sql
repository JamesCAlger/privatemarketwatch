-- Slice 7 Part 2 final review (M1): one row per (accession, context_id, correction_field) in int_position_value_before, a null
-- context counted as one value. A second row would make the clearing facts (facts.rows_value_before) keep one value silently.
-- Ceiling 0, error.
select accession || '|' || coalesce(context_id, '') || '|' || correction_field as key_, count(*) as n
from {{ ref('int_position_value_before') }}
group by accession, coalesce(context_id, ''), correction_field
having count(*) > 1
