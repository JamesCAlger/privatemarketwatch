-- Text slice L task L8 (2026-11-28): the outcomes of the name corrections by field, store, fund and outcome|reason, with the key
-- resolution. These are the figures behind var name_correction_outcome_max and baseline section 8. Read-only.
select a.field, a.store, a.cik, a.outcome || '|' || coalesce(a.reason, '') as outcome_key, a.key_resolution, count(*) as n
from int_correction_application a
where a.field in ('issuer_name', 'instrument_description')
group by all
order by 1, 2, 3, 4, 5
