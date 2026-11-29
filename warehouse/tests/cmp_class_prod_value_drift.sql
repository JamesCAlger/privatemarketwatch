-- Text slice C task C2 fix round 1 (review M3): seed class_prod_value is a copy of production's value set per class field,
-- measured 2026-11-29 by scripts/text/q_c2_1_prod_value_sets.sql. This test re-measures it on every full build from
-- fact_observation (published rows) and returns each value production holds that the seed lacks, and each seed value
-- production no longer holds. Ceiling 0: if production's set moves, the roll-up targets must be re-checked and the seed
-- re-measured; a silent drift would let a roll-up target name a value production no longer uses, or miss a new one.
-- Reads a mart, so it is not built in the CI fixture (like the cmp_ tests). Counts (rows_measured) are not compared:
-- they move with every production build.
-- Task C3 (controller ruling 7): severity warn. Production can change independently of this branch and must not stop the build;
-- a warning here means re-measure the seed and re-check the roll-up targets (class_rollup_target_in_prod_set stays an error).
{{ config(severity='warn', warn_if='>0') }}
with prod as (
    select distinct field, coalesce(nullif(trim(value), ''), '(empty)') as value
    from (
        select 'asset_category' as field, asset_category_as_read as value from {{ ref('fact_observation') }} where is_published
        union all select 'lien_position', lien_position_as_read from {{ ref('fact_observation') }} where is_published
        union all select 'instrument_type', instrument_type_as_read from {{ ref('fact_observation') }} where is_published
        union all select 'asset_class', asset_class from {{ ref('fact_observation') }} where is_published
        union all select 'exposure_type', exposure_type from {{ ref('fact_observation') }} where is_published
        union all select 'index_classification', index_classification from {{ ref('fact_observation') }} where is_published
    )
)
, seed as (
    select field, value from {{ ref('class_prod_value') }}
)
select p.field, p.value, 'in production, not in the seed' as problem
from prod p left join seed s on s.field = p.field and s.value = p.value
where s.field is null
union all
select s.field, s.value, 'in the seed, not in production'
from seed s left join prod p on p.field = s.field and p.value = s.value
where p.field is null
