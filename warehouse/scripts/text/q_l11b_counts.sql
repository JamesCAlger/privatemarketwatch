-- L11 part B: after counts. Positions per fund by has_page_row / page_row_found_by; whole-label issuers; corrected-basis checks by result.
select 'positions' as what, right(cik,4) as cik, coalesce(page_row_found_by, 'none') as k1, cast(has_page_row as varchar) as k2, status as k3, count(*) as n
from int_name_corrected where field = 'issuer' and is_published group by all
union all
select 'constraint', right(cik,4), constraint_name, result, coalesce(reason, ''), count(*)
from int_name_corrected_constraint where result <> 'not_applicable' and not (constraint_name like 'N2%' and result = 'pass') and not (constraint_name = 'whole_label_no_page_row' and result = 'pass') group by all
union all
select 'finding', right(cik,4), constraint_name, finding_id, cast(positions as varchar), count(*) from int_name_corrected_finding group by all
union all
select 'listing', right(cik,4), unit_kind, unit_key, key_a, sum(rows_in_unit) from int_name_corrected_listing group by all
order by 1, 2, 3, 4, 5
