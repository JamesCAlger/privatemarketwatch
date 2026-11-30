-- C10: the effect of the issuer_category corrections on the roll-up. (a) outcome of the 31 corrections by issuer kind set; (b) positions whose issuer kind an applied
-- correction set (int_class_position issuer_kind_from correction) and how many of them have a changed exposure_type, asset_class or index_classification
-- against int_class_position_read; (c) the same for ALL positions (any difference between int_class_position and int_class_position_read); (d) rows of
-- int_class_corrected that differ from the read, by field and reason.
select 'a outcomes' as part, a.outcome || '|' || coalesce(a.reason, '') as k1, c.value_after as k2, cast(count(*) as varchar) as n
from int_correction_application a join int_correction_class c on c.correction_id = a.correction_id and c.accession = a.accession and c.context_id = a.context_id
where a.step = 'class' and c.field_row = 'issuer_kind' group by all
union all
select 'b issuer kind set by correction', p.issuer_kind_from, null
    , count(*) || ' positions; exposure changed ' || count(*) filter (where p.prod_exposure_type is distinct from r.prod_exposure_type)
      || ', asset_class changed ' || count(*) filter (where p.prod_asset_class is distinct from r.prod_asset_class)
      || ', index changed ' || count(*) filter (where p.prod_index_classification is distinct from r.prod_index_classification)
from int_class_position p join int_class_position_read r on r.accession = p.accession and r.context_id = p.context_id
where p.issuer_kind_from = 'correction' group by all
union all
select 'c any position differs from the read', null, null
    , count(*) filter (where p.prod_asset_category is distinct from r.prod_asset_category or p.prod_lien_position is distinct from r.prod_lien_position
        or p.prod_instrument_type is distinct from r.prod_instrument_type or p.prod_asset_class is distinct from r.prod_asset_class
        or p.prod_exposure_type is distinct from r.prod_exposure_type or p.prod_index_classification is distinct from r.prod_index_classification) || ' of ' || count(*)
from int_class_position p join int_class_position_read r on r.accession = p.accession and r.context_id = p.context_id
union all
select 'd int_class_corrected differs from read', field, coalesce(reason, '(none)'), cast(count(*) as varchar)
from int_class_corrected where differs_from_read group by all
union all
select 'e int_class_corrected rows', null, null, count(*) || ' rows; ' || count(distinct accession || context_id) || ' positions'
from int_class_corrected
order by 1, 2, 3
