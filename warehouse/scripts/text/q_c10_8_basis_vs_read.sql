-- C10: where the comparison basis (int_class_read_basis: the read before any name correction) differs from the read of record (int_class_position_read), by read_by.
-- Also the per-field count of positions whose rolled-up value differs. Expected: only the positions read from a corrected instrument text or a
-- corrected-page position whose text a name correction supplies.
select r.read_by as read_by_of_record, b.read_by as read_by_basis
    , count(*) positions
    , count(*) filter (where b.prod_asset_category is distinct from r.prod_asset_category) asset_category
    , count(*) filter (where b.prod_lien_position is distinct from r.prod_lien_position) lien
    , count(*) filter (where b.prod_instrument_type is distinct from r.prod_instrument_type) instrument_type
    , count(*) filter (where b.prod_asset_class is distinct from r.prod_asset_class) asset_class
    , count(*) filter (where b.prod_exposure_type is distinct from r.prod_exposure_type) exposure_type
    , count(*) filter (where b.prod_index_classification is distinct from r.prod_index_classification) index_classification
    , count(*) filter (where b.issuer_kind_rollup is distinct from r.issuer_kind_rollup) issuer_kind
from int_class_position_read r join int_class_read_basis b on b.accession = r.accession and b.context_id = r.context_id
group by all order by 1, 2
