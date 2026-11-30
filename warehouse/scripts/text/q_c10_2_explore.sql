-- C10: exploration before the build. The 232 deferred class corrections against the read's rolled-up value of the same position (int_class_position),
-- by field and relation. Target not a published position shows 'no_position_row'.
with d as (
    select a.correction_id, a.field, a.cik, a.accession, a.context_id, a.store, a.target_role
        , c.value, nullif(trim(c.value), '') as v
    from int_correction_application a join stg_correction c on c.correction_id = a.correction_id
    where a.field in ('asset_category', 'instrument_type', 'lien_position', 'issuer_category', 'index_classification', 'asset_class', 'exposure_type')
)
select d.field, d.cik, p.rollup_status
    , case when p.accession is null then 'no_position_row'
        else cast((case d.field
            when 'asset_category' then p.prod_asset_category when 'instrument_type' then p.prod_instrument_type
            when 'lien_position' then p.prod_lien_position when 'index_classification' then p.prod_index_classification
            when 'asset_class' then p.prod_asset_class when 'exposure_type' then p.prod_exposure_type
            when 'issuer_category' then p.issuer_kind_rollup end is not distinct from
            case when d.field = 'issuer_category' then case d.v when 'CORPORATE' then 'company' when 'FUND' then 'fund_vehicle' end else d.v end
          ) as varchar) end as same
    , count(*) n
from d left join int_class_position p on p.accession = d.accession and p.context_id = d.context_id
group by all order by 1, 2, 3, 4
