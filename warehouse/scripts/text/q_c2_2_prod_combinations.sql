-- Text slice C task C2: for every combination of production's lower fields (asset_category_as_read, lien_position_as_read,
-- instrument_type_as_read), the distinct roll-ups (asset_class, exposure_type, index_classification) with row counts per
-- fund. Published rows, all quarters. n_rollups > 1 marks a combination whose roll-up depends on something else.
with c as (
    select coalesce(nullif(asset_category_as_read, ''), '(empty)') as cat,
           coalesce(nullif(lien_position_as_read, ''), '(empty)') as lien,
           coalesce(nullif(instrument_type_as_read, ''), '(empty)') as typ,
           asset_class, exposure_type, index_classification, cik
    from fact_observation where is_published
), g as (
    select cat, lien, typ, asset_class, exposure_type, index_classification,
           count(*) as rows_n,
           count(*) filter (where cik = '0001287750') as ares,
           count(*) filter (where cik = '0001803498') as bcred,
           count(*) filter (where cik = '0001812554') as blue_owl,
           count(*) filter (where cik = '0001837532') as apollo,
           count(*) filter (where cik = '0001838126') as hps
    from c group by all
)
select *, count(*) over (partition by cat, lien, typ) as n_rollups
from g
order by cat, lien, typ, rows_n desc
