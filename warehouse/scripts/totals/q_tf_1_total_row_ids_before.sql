-- Totals slice final fix wave (2026-12-01): the printed-total-row finding ids before the change (schedule_seq in the id).
-- Run once on the build of 44987cb5, output saved to scratch; q_tf_2 compares. Read-only. Run from warehouse/.
select finding_id, cik, cast(report_date as varchar) as report_date, status, schedule_seq, finding_key, printed_rows
from main.int_page_total_row_finding
order by cik, report_date, status, schedule_seq, finding_key
