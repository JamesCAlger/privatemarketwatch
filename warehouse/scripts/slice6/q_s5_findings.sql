-- Slice 6 S5 (2026-12-14): the new findings of the ledger by source, with their size (ledger_finding_size): findings, positions, sum
-- of fair_value_latest and fair_value_all (USD m; a position in two findings of one source is counted twice). Then the counts by
-- source, kind and fund. Read-only.
select f."check", count(*) as findings, sum(s.positions) as positions
     , round(sum(s.fair_value_latest) / 1e6, 1) as fv_latest_musd, round(sum(s.fair_value_all) / 1e6, 1) as fv_all_musd
from main.ledger_finding f
join main.ledger_finding_size s on s.finding_id = f.finding_id
group by all
order by 1
