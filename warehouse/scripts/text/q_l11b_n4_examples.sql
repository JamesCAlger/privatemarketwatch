-- L11 part B: the N4 _corrected failures, examples per fund (page value against the label value held).
select right(cik,4) as cik, report_date, reason, left(value, 50) as page_value, left(detail, 90) as label_value
from int_name_corrected_constraint
where constraint_name like 'N%_corrected' and result = 'fail' and constraint_name <> 'N2_issuer_present_corrected'
order by cik, report_date limit 8
