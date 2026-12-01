-- Totals slice T8: findings of the ledger per check and fund, with their state (all open while the store is empty).
-- Run from warehouse/: .venv\Scripts\python.exe scripts\slice5\run_sql_db.py target\warehouse.duckdb scripts\totals\q_t8_1_findings_by_check.sql 200
select s."check", s.cik, s.state, count(*) as findings
from main.ledger_state s
group by all
order by 1, 2, 3
