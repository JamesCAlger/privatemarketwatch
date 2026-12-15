-- Slice 6 S8 (2026-12-15): size coverage per ledger source: findings, findings with a size row, by size basis, findings with a null
-- size and the reason, positions, and the sums of fair_value_latest and fair_value_all in USD m. Then the findings with a null size.
-- Read-only.
select f."check", s.size_basis, count(*) as findings, count(s.finding_id) as with_size_row
    , count(*) filter (where s.fair_value_latest is null) as null_size
    , sum(s.positions) as positions
    , round(sum(s.fair_value_latest) / 1e6, 1) as fv_latest_m
    , round(sum(s.fair_value_all) / 1e6, 1) as fv_all_m
    , string_agg(distinct s.size_null_reason, '; ') as null_reasons
from main.ledger_finding f
left join main.ledger_finding_size s on s.finding_id = f.finding_id
group by all
union all
select '(all)', null, count(*), count(s.finding_id), count(*) filter (where s.fair_value_latest is null), sum(s.positions)
    , round(sum(s.fair_value_latest) / 1e6, 1), round(sum(s.fair_value_all) / 1e6, 1), null
from main.ledger_finding f
left join main.ledger_finding_size s on s.finding_id = f.finding_id
order by 1, 2
