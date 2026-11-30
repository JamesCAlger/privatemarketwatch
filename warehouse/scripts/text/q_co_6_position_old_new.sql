-- Owner rulings of 2026-11-30: old -> new per published position (int_class_position, base snapshot at 21c615b6 against the live
-- build), per fund and the change in category, lien, type, issuer kind, grade and status, and in the six production-schema roll-up fields.
-- ruling: A (category debt_unspecified -> loan on a revolver or delayed-draw position), B (type on the "(DD)" line), D (fund_vehicle_step_from
-- set), other. Positions; latest-quarter fair value (millions, int_field_corrected) where it moves the roll-up.
attach '../scratch/2026-11-30_owner_rulings/base_21c615b6.duckdb' as base (read_only);
with o as (select * from base.main.int_class_position),
n as (select * from main.int_class_position),
j as (
    select n.cik, n.report_date, n.accession, n.context_id
        , o.category as cat_old, n.category as cat_new, o.lien as lien_old, n.lien as lien_new
        , o.instrument_type as type_old, n.instrument_type as type_new, o.issuer_kind as ik_old, n.issuer_kind as ik_new
        , o.category_grade as grade_old, n.category_grade as grade_new, o.category_status as status_old, n.category_status as status_new
        , o.prod_asset_category as ac_old, n.prod_asset_category as ac_new
        , (o.prod_lien_position is distinct from n.prod_lien_position or o.prod_instrument_type is distinct from n.prod_instrument_type
           or o.prod_asset_class is distinct from n.prod_asset_class or o.prod_exposure_type is distinct from n.prod_exposure_type
           or o.prod_index_classification is distinct from n.prod_index_classification
           or o.rollup_status is distinct from n.rollup_status) as other_rollup_moved
        , n.category_fund_vehicle_step_from
    from n join o using (accession, context_id)
),
latest as (select cik, max(report_date) as q from n group by cik),
fv as (select accession, context_id, value from int_field_corrected where field = 'fair_value')
select j.cik
    , case when j.category_fund_vehicle_step_from is not null then 'D'
           when j.cat_old = 'debt_unspecified' and j.cat_new = 'loan' then 'A'
           when j.type_old is distinct from j.type_new then 'B or other type'
           else 'other' end as ruling
    , j.cat_old || ' -> ' || j.cat_new as category, coalesce(j.type_new, '') as type_new
    , coalesce(j.type_old, '') || ' -> ' || coalesce(j.type_new, '') as type
    , coalesce(j.grade_old, '') || ' -> ' || coalesce(j.grade_new, '') as grade
    , coalesce(j.status_old, '') || ' -> ' || coalesce(j.status_new, '') as status
    , coalesce(j.ac_old, '') || ' -> ' || coalesce(j.ac_new, '') as prod_asset_category
    , j.other_rollup_moved
    , count(*) as positions
    , count(*) filter (where j.report_date = l.q) as positions_latest
    , round(coalesce(sum(fv.value) filter (where j.report_date = l.q), 0) / 1e6, 1) as fv_latest_m
from j join latest l on l.cik = j.cik
left join fv on fv.accession = j.accession and fv.context_id = j.context_id
where j.cat_old is distinct from j.cat_new or j.lien_old is distinct from j.lien_new or j.type_old is distinct from j.type_new
   or j.ik_old is distinct from j.ik_new or j.grade_old is distinct from j.grade_new or j.status_old is distinct from j.status_new
   or j.ac_old is distinct from j.ac_new or j.other_rollup_moved
group by all
order by j.cik, ruling, positions desc
