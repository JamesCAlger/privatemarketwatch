-- Slice 6: position statuses read from footnotes, by status code, fund, grade and whether published.
select s.status_code, s.cik, s.grade, count(*) as positions, count(*) filter (where r.is_published) as published
     , min(s.report_date) as first_date, max(s.report_date) as last_date
from main.int_position_status s join main.int_row_corrected r using (accession, context_id)
group by all order by 1, 2, 3
