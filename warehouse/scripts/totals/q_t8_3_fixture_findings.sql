-- Totals slice T8: every finding of a ledger_finding table with its seen text (used on the CI fixture's database).
select finding_id, "check", cik, report_date, seen
from main.ledger_finding
order by 1
