-- C10: the distinct values the 232 class corrections set (stg_correction.value), by field; and the outcome they have today (deferred before the build).
select a.field, coalesce(nullif(trim(c.value), ''), '(empty)') as value, a.outcome, a.reason, count(*) n
from int_correction_application a join stg_correction c on c.correction_id = a.correction_id
where a.field in ('asset_category', 'instrument_type', 'lien_position', 'issuer_category', 'index_classification', 'asset_class', 'exposure_type')
group by all order by 1, 2, 3
