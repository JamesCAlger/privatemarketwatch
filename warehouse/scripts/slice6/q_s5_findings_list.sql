-- Slice 6 S5 (2026-12-14): every new finding with its size, largest fair_value_latest first. Read-only.
select f."check", f.cik, f.summary, f.seen, s.positions, s.latest_report_date
     , round(s.fair_value_latest / 1e6, 1) as fv_latest_musd, round(s.fair_value_all / 1e6, 1) as fv_all_musd, f.finding_id
from main.ledger_finding f
join main.ledger_finding_size s on s.finding_id = f.finding_id
order by s.fair_value_latest desc, f.finding_id
