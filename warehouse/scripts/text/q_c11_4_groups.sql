-- C11 (exploration before the model): the non-equal groups of this layer's class against production's, compared positions only
with base as (
    select c.accession, c.context_id, coalesce(c.production_context_id, c.context_id) pctx, c.cik
    from cmp_row_set c
    where c.side = 'both' and c.basis = 'published'
      and not exists (select 1 from cmp_excluded_quarter x where x.cik = c.cik and x.report_date = c.report_date)
)
, prod as (
    select accession_number, src_context_id
        , nullif(trim(asset_category_as_read), '') asset_category, nullif(trim(lien_position_as_read), '') lien_position
        , nullif(trim(instrument_type_as_read), '') instrument_type, nullif(trim(asset_class), '') asset_class
        , nullif(trim(exposure_type), '') exposure_type, nullif(trim(index_classification), '') index_classification
    from fact_observation where is_published
)
, l as (
    select b.cik, k.field, nullif(k.value, '(empty)') here
        , case k.field when 'asset_category' then p.asset_category when 'lien_position' then p.lien_position
            when 'instrument_type' then p.instrument_type when 'asset_class' then p.asset_class
            when 'exposure_type' then p.exposure_type else p.index_classification end prod
        , q.category, q.category_status, q.lien, q.instrument_type it, q.issuer_kind_from, q.rollup_status, k.correction_id
    from base b
    join int_class_corrected k on k.accession = b.accession and k.context_id = b.context_id
    join int_class_position q on q.accession = b.accession and q.context_id = b.context_id
    left join prod p on p.accession_number = b.accession and p.src_context_id = b.pctx
)
select field, here, prod, category, lien, it, issuer_kind_from, count(*) n
from l
where here is distinct from prod
group by all
order by n desc
limit 150
