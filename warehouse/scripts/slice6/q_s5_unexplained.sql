-- Slice 6 S4 (2026-12-14): the values in unexplained, per field, reader status and reason, fund; with one example (the latest row).
-- Read-only.
select field, status, reader_reason, cik, count(*) as n_values
     , max_by(accession || ' ' || context_id || ' ' || cast(report_date as varchar), report_date) as example
from main.int_unresolved_reason
where reason_id = 'unexplained'
group by all
order by 1, 2, 3, 4
