-- Slice 6 S4/S5 (2026-12-14): every finding id of the ledger, sorted, with its check (the list behind
-- q_s5_ledger_ids.sql). Run with a row limit above the ledger's size (5000). Read-only.
select "check", finding_id from main.ledger_finding order by finding_id
