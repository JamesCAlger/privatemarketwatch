-- Baseline: a position should keep one asset category across its observations.
-- Slice 6 S7 (2026-12-15): PINNED (macro pin_config): fails when the count differs from the recorded number in either direction; reason in var pin_reason.
{{ config(**pin_config(var('baseline_max')['one_asset_category_per_position'])) }}
select position_id, count(distinct asset_category_as_read) as values_seen
from {{ ref('fact_observation') }}
group by 1
having count(distinct asset_category_as_read) > 1
