-- C10: class corrections that target a position where the comparison basis (int_class_read_basis) differs from the read of record (int_class_position_read) in any
-- rolled-up field, with both values of the corrected field. Expected small: the basis differs only on positions read from a name-corrected instrument text.
select c.correction_id, c.field, c.cik, c.outcome_key, c.value_after, c.value_before as basis_value
    , case c.field_row when 'asset_category' then r.prod_asset_category when 'lien_position' then r.prod_lien_position when 'instrument_type' then r.prod_instrument_type
        when 'asset_class' then r.prod_asset_class when 'exposure_type' then r.prod_exposure_type when 'index_classification' then r.prod_index_classification
        when 'issuer_kind' then r.issuer_kind_rollup end as record_value
    , r.read_by as read_by_of_record
from int_correction_class c
join int_class_position_read r on r.accession = c.accession and r.context_id = c.context_id
join int_class_read_basis b on b.accession = c.accession and b.context_id = c.context_id
where b.prod_asset_category is distinct from r.prod_asset_category or b.prod_lien_position is distinct from r.prod_lien_position
   or b.prod_instrument_type is distinct from r.prod_instrument_type or b.prod_asset_class is distinct from r.prod_asset_class
   or b.prod_exposure_type is distinct from r.prod_exposure_type or b.prod_index_classification is distinct from r.prod_index_classification
   or b.issuer_kind_rollup is distinct from r.issuer_kind_rollup
order by 1
