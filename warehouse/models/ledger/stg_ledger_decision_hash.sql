-- Totals slice T8 (2026-11-30): the recorded list of decision hashes, ledger/decision_hashes.txt (var
-- ledger_hashes_file), one hash per line in the order the decisions were recorded. Written only by
-- ledger/record_decision.py. seq is the line number (1 = first recorded). An empty file gives no row.
select
    trim(decision_id) as decision_id
    , row_number() over () as seq
from read_csv('{{ var("ledger_hashes_file") }}', header = false, columns = {'decision_id': 'VARCHAR'})
where trim(coalesce(decision_id, '')) <> ''
