-- Text slice C task C2: production's value set for each of the six class fields, published rows of fact_observation, all
-- quarters, the five funds. Empty and null are shown as '(empty)'. This is the measured set the roll-up targets must lie in
-- (seed class_prod_value). Consistency with production, not correctness.
select field, coalesce(nullif(trim(value), ''), '(empty)') as value, count(*) as rows_n, count(distinct cik) as funds
from (
    select 'asset_category' as field, asset_category_as_read as value, cik from fact_observation where is_published
    union all select 'lien_position', lien_position_as_read, cik from fact_observation where is_published
    union all select 'instrument_type', instrument_type_as_read, cik from fact_observation where is_published
    union all select 'asset_class', asset_class, cik from fact_observation where is_published
    union all select 'exposure_type', exposure_type, cik from fact_observation where is_published
    union all select 'index_classification', index_classification, cik from fact_observation where is_published
)
group by all
order by field, rows_n desc
