-- Text slice C task C10: none of the seven class fields is deferred any more (they were deferred field_not_held until C10: 232 corrections).
-- Ceiling 0. A new class field in the stores, or a class correction that reaches no step, fails here (and in test int_correction_outcome_listed
-- if its outcome is unlisted).
select a.correction_id, a.field, a.store, a.outcome, a.reason
from {{ ref('int_correction_application') }} a
where a.field in ('asset_category', 'instrument_type', 'lien_position', 'issuer_category', 'index_classification', 'asset_class', 'exposure_type')
  and (a.outcome = 'deferred' or a.step is distinct from 'class')
