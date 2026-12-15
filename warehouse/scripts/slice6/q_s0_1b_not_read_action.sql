-- Slice 6 S0 item 1b: the text_not_read values on published positions by fund, field, action and unread input.
select f.cik, f.field, f.action, a.unread_input, count(*) as n_values
     , min(f.report_date) as first_date, max(f.report_date) as last_date
from main.int_field_corrected f
join main.int_row_corrected r using (accession, context_id)
left join main.action_field a on a.action = f.action and a.field = f.field
where r.is_published and f.status = 'unresolved' and f.reason = 'text_not_read'
group by all order by 1, 2, 3
