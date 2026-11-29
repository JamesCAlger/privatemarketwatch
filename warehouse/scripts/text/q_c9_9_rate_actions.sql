-- C9: guard for q_c9_8: the actions int_field_corrected carries on interest_rate and principal_amount (published), with row counts, so a
-- zero in q_c9_8 is not a misspelt action.
with pos as (select accession, context_id from int_row_corrected where is_published)
select field, coalesce(action, '(null)') as action, count(*) as n_rows, count(value) as with_value
from int_field_corrected semi join pos using (accession, context_id)
where field in ('interest_rate', 'principal_amount')
group by all order by 1, 3 desc
