-- Text slice C task C10 fix round 1 (review finding 3): no class correction may target a position where the comparison basis
-- (int_class_read_basis: the read before any name correction) differs from the read of record (int_class_position_read: the read after name
-- corrections) in the read's own fields (category, lien, instrument type, issuer kind) or after the roll-up. 32 positions differ on
-- 2026-11-29 (24 in the read's own fields, 8 after the roll-up); none is a correction target. Ceiling 0 (warn since the final fix wave, below).
-- WHAT TO DO WHEN IT FIRES: the correction was judged against the read of the PRINTED text, not the read of record, so a correct correction can be
-- applied (the basis differs from it) and a wrong one can be reproduced. Judge that correction against the read of record (the corrected-text read
-- of int_class_position_read) by hand, record the verdict, then either move the name-correction step below the class step or give the basis the
-- corrected text for that position. Do not raise the ceiling.
-- Final fix wave (ruling 48): severity WARN (was error), ceiling 0 unchanged. int_class_read_basis and int_correction_class are upstream of
-- int_correction_application and so of the amounts and names layers; as an error, a firing would skip them in a dbt build. What to do when it
-- fires (above) is unchanged.
{{ config(severity='warn', warn_if='>0') }}
select
    c.correction_id
    , c.field
    , c.accession
    , c.context_id
    , c.outcome_key
from {{ ref('int_correction_class') }} c
join {{ ref('int_class_position_read') }} r on r.accession = c.accession and r.context_id = c.context_id
join {{ ref('int_class_read_basis') }} b on b.accession = c.accession and b.context_id = c.context_id
where b.category is distinct from r.category
   or b.lien is distinct from r.lien
   or b.instrument_type is distinct from r.instrument_type
   or b.issuer_kind is distinct from r.issuer_kind
   or b.prod_asset_category is distinct from r.prod_asset_category
   or b.prod_lien_position is distinct from r.prod_lien_position
   or b.prod_instrument_type is distinct from r.prod_instrument_type
   or b.prod_asset_class is distinct from r.prod_asset_class
   or b.prod_exposure_type is distinct from r.prod_exposure_type
   or b.prod_index_classification is distinct from r.prod_index_classification
   or b.issuer_kind_rollup is distinct from r.issuer_kind_rollup
