-- Slice 6 S9/S10b/S10c (2026-12-15): the sorted finding ids of the ledger with their check, for the before list
-- (scripts/slice6/s9_ledger_ids_before.tsv). Read-only.
select "check", finding_id from main.ledger_finding order by finding_id
