-- Baseline: a position should belong to one borrower across its observations.
-- Slice 6 S7 (2026-12-15): PINNED (macro pin_config): fails when the count differs from the recorded number in either direction; reason in var pin_reason.
{{ config(**pin_config(var('baseline_max')['one_borrower_per_position'])) }}
select position_id, count(distinct entity_id) as borrowers
from {{ ref('fact_observation') }}
group by 1
having count(distinct entity_id) > 1
