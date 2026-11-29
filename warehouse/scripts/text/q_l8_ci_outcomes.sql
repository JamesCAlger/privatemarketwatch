-- Text slice L task L8: the outcomes of the fixture's name corrections (run against the CI fixture database ci.duckdb). Read-only.
select a.store, a.context_id, a.field, a.outcome, a.reason, a.applied_at_step, a.value_before, a.value_after
from int_correction_application a
where a.field in ('issuer_name', 'instrument_description')
order by 1, 2, 3
