-- C10: the values of the per-field status columns of int_class_rollup_resolved (and the roll-up's empty sentinel), for the reasons of int_correction_class.
select 'asset_category' f, prod_asset_category_status s, count(*) n, count(*) filter (where prod_asset_category is null) null_value from int_class_rollup_resolved group by all
union all select 'lien_position', prod_lien_position_status, count(*), count(*) filter (where prod_lien_position is null) from int_class_rollup_resolved group by all
union all select 'instrument_type', prod_instrument_type_status, count(*), count(*) filter (where prod_instrument_type is null) from int_class_rollup_resolved group by all
union all select 'asset_class', prod_asset_class_status, count(*), count(*) filter (where prod_asset_class is null) from int_class_rollup_resolved group by all
union all select 'exposure_type', prod_exposure_type_status, count(*), count(*) filter (where prod_exposure_type is null) from int_class_rollup_resolved group by all
union all select 'index_classification', prod_index_classification_status, count(*), count(*) filter (where prod_index_classification is null) from int_class_rollup_resolved group by all
order by 1, 2
