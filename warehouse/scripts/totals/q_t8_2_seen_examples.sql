-- Totals slice T8: one example finding per check, with its id, period, summary and seen text.
select "check", finding_id, report_date, summary, seen
from main.ledger_finding
qualify row_number() over (partition by "check" order by finding_id) = 1
order by 1
