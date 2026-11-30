-- C12: the class corrections on the fixture (run on a fixture database ci.duckdb): outcome in int_correction_application and the
-- class step's own row, with the read it was judged against.
select a.context_id, c.field, a.outcome, a.reason, a.applied_at_step, a.value_after, k.class_basis, k.outcome_key, k.value_before
from stg_correction c
join int_correction_application a on a.correction_id = c.correction_id
left join int_correction_class k on k.correction_id = c.correction_id
where c.field in ('asset_category', 'instrument_type', 'lien_position', 'issuer_category', 'asset_class', 'exposure_type', 'index_classification')
