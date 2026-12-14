-- Baseline: a position should keep one instrument type across its observations. Blanks are not counted.
-- Slice 6 S7 (2026-12-15): PINNED (macro pin_config): fails when the count differs from the recorded number in either direction; reason in var pin_reason.
{{ config(**pin_config(var('baseline_max')['one_instrument_type_per_position'])) }}
select position_id, count(distinct instrument_type_as_read) as values_seen
from {{ ref('fact_observation') }}
group by 1
having count(distinct instrument_type_as_read) > 1
