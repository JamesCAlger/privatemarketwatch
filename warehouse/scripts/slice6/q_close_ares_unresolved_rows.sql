-- Slice 6 close (2026-12-15): one fund's rows with no decided role (group no_term_fact) by report date. Read-only.
select d.report_date, count(*) as row_count
from main.int_unresolved_row_detail d
where d.cik = '0001287750' and d.group_id = 'no_term_fact'
group by all order by 1
