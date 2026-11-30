-- C12: the rows the new fixture cases should give (run on a fixture database ci.duckdb): fund 3 issuer kind grade, the class
-- findings, and int_class_corrected where a correction stands or the value differs from the read.
select 'read' as part, cik, context_id, field, value, grade as detail, status as detail2 from int_text_class_read
where cik = '0000000003' and field = 'issuer_kind'
union all
select 'finding', cik, cast(positions as varchar), constraint_name, finding_id, null, null from int_text_class_finding
union all
select 'corrected', cik, context_id, field, value, value_read, cast(differs_from_read as varchar) || ' ' || coalesce(correction_outcome, '')
from int_class_corrected where correction_id is not null or differs_from_read
