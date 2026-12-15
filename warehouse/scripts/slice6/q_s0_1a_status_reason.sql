-- Slice 6 S0 item 1a: field values on published positions by field, status and reason (int_field_corrected).
select f.field, f.status, coalesce(f.reason, '') as reason, count(*) as n_values
     , count(distinct f.accession || '|' || f.context_id) as positions
from main.int_field_corrected f
join main.int_row_corrected r using (accession, context_id)
where r.is_published
group by all
order by f.field, n_values desc
