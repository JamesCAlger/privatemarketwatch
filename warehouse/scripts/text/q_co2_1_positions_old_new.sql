-- Ruling 57 (owner 2026-11-30): every published position whose class changed between the base build (5596b0ff, a copy attached
-- read-only) and the live build, grouped by fund, printed instrument text and old -> new category, lien, type, step column and the
-- production-schema roll-up; with production's own asset category, lien and exposure for them (cmp_class value_production) and the
-- latest-quarter fair value (millions, int_field_corrected).
attach '../scratch/2026-11-30_owner_rulings/base_5596b0ff.duckdb' as base (read_only);
with o as (select * from base.main.int_class_position), n as (select * from main.int_class_position),
cell as (select accession, context_id, any_value(value) as instrument_text from int_text_name_read
         where part = 'instrument_text' and is_published group by all),
prod as (select accession, context_id
             , any_value(value_production) filter (where field = 'asset_category') as prod_ac
             , any_value(value_production) filter (where field = 'lien_position') as prod_lien
             , any_value(value_production) filter (where field = 'instrument_type') as prod_type
             , any_value(value_production) filter (where field = 'exposure_type') as prod_ex
             , any_value(value_production) filter (where field = 'asset_class') as prod_acl
             , any_value(value_production) filter (where field = 'index_classification') as prod_ix
         from cmp_class group by all),
latest as (select cik, max(report_date) as q from n group by cik),
fv as (select accession, context_id, value from int_field_corrected where field = 'fair_value')
select n.cik, c.instrument_text
    , o.category || ' -> ' || n.category as category
    , coalesce(o.lien, '') || ' -> ' || coalesce(n.lien, '') || ' (' || coalesce(n.lien_status, '') || ')' as lien
    , coalesce(o.instrument_type, '') || ' -> ' || coalesce(n.instrument_type, '') as type
    , coalesce(n.category_fund_vehicle_step_from, '') as step_from, coalesce(n.category_grade, '') as grade
    , o.prod_asset_category || '/' || coalesce(o.prod_lien_position, '') || '/' || coalesce(o.prod_instrument_type, '') || '/'
      || coalesce(o.prod_asset_class, '?') || '/' || o.prod_exposure_type || '/' || coalesce(o.prod_index_classification, '?') as rollup_old
    , n.prod_asset_category || '/' || coalesce(n.prod_lien_position, '') || '/' || coalesce(n.prod_instrument_type, '') || '/'
      || coalesce(n.prod_asset_class, '?') || '/' || n.prod_exposure_type || '/' || coalesce(n.prod_index_classification, '?') as rollup_new
    , n.rollup_status
    , coalesce(p.prod_ac, '-') || '/' || coalesce(p.prod_lien, '-') || '/' || coalesce(p.prod_type, '-') || '/' || coalesce(p.prod_acl, '-')
      || '/' || coalesce(p.prod_ex, '-') || '/' || coalesce(p.prod_ix, '-') as production_holds
    , count(*) as positions, count(*) filter (where n.report_date = l.q) as positions_latest
    , round(coalesce(sum(fv.value) filter (where n.report_date = l.q), 0) / 1e6, 1) as fv_latest_m
from n join o using (accession, context_id)
join latest l on l.cik = n.cik
left join cell c using (accession, context_id)
left join prod p using (accession, context_id)
left join fv using (accession, context_id)
where o.category is distinct from n.category or o.lien is distinct from n.lien or o.instrument_type is distinct from n.instrument_type
   or o.category_grade is distinct from n.category_grade or o.prod_asset_category is distinct from n.prod_asset_category
   or o.prod_lien_position is distinct from n.prod_lien_position or o.prod_index_classification is distinct from n.prod_index_classification
   or o.prod_asset_class is distinct from n.prod_asset_class or o.rollup_status is distinct from n.rollup_status
group by all order by 1, 2, positions desc
