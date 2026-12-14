-- Slice 6: the published past-dated maturities by fund and non-accrual status, with fair value at or below 1 pct of principal.
select f.cik, n.nonaccrual_status, count(*) as positions
     , count(*) filter (where coalesce(fv.value, 0) <= 0.01 * pa.value) as fv_under_1pct_of_principal
from main.int_field_corrected f
join main.int_row_corrected r using (accession, context_id)
left join main.int_position_nonaccrual n using (accession, context_id)
left join main.int_field_corrected fv on fv.accession = f.accession and fv.context_id = f.context_id and fv.field = 'fair_value'
left join main.int_field_corrected pa on pa.accession = f.accession and pa.context_id = f.context_id and pa.field = 'principal_amount'
where f.field = 'maturity_date' and f.value_date < f.report_date and r.is_published
group by all order by 1, 2
