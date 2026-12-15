-- Slice 6 S8 (2026-12-15): the five largest findings by fair_value_latest per size basis, to read the sizes against the findings'
-- own numbers (a gap is the block's difference in dollars; a printed total the row's printed fair value in dollars). Read-only.
select * from (
    select s.size_basis, s.finding_id, s.positions, s.latest_report_date, round(s.fair_value_latest / 1e6, 2) as fv_latest_m
        , round(s.fair_value_all / 1e6, 2) as fv_all_m, left(f.summary, 140) as summary
        , row_number() over (partition by s.size_basis order by s.fair_value_latest desc) as rn
    from main.ledger_finding_size s join main.ledger_finding f using (finding_id)
) where rn <= 5
order by size_basis, rn
