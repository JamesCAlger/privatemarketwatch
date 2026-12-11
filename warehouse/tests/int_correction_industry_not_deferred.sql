-- Text slice I task I6 (2026-12-07): no industry correction (extracted_industry) is deferred any more (all 328 were deferred field_not_held
-- until I6) and every one acts at step industry. Ceiling 0. A new store that carries the field with no correction_field row fails
-- tests/readings_correction_field_mapped.sql; one that reaches another step or stays deferred fails here.
select a.correction_id, a.field, a.store, a.step, a.outcome, a.reason
from {{ ref('int_correction_application') }} a
where a.field = 'extracted_industry'
  and (a.outcome = 'deferred' or a.step is distinct from 'industry')
