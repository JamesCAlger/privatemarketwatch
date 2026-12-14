-- Slice 6 S6 item 10 (2026-12-14): the sum of pct of net assets per fund and report date, on the final values (int_observation), for
-- the owner to pick production's range. MEASUREMENT ONLY; no finding is built. Production's three rules:
--   A07   (pipeline/oracle_checks.py:538-580)        published rows; fails outside 50 to 250; a fund-date with no row reporting the
--                                                    field is skipped; warns when a row is above 25 in absolute value
--   PCT01 (pipeline/validate_holdings.py:1576-1595)  BDC rows with a non-zero percent, at least 5 of them; flags a sum above 225
--                                                    (high_pct_sum) or below 50 (low_pct_sum)
--   F22   (pipeline/validate_fund_financials.py:703-709)  fails below 50 or above 400
-- rows: positions with a value; nonzero: positions with a value other than 0; rows_above_25: positions whose value is above 25 in
-- absolute value (A07's warning). Read-only.
with s as (
    select cik, report_date, count(pct_of_net_assets) as rows, count(*) filter (where pct_of_net_assets <> 0) as nonzero
         , round(sum(pct_of_net_assets), 2) as pct_sum
         , round(sum(pct_of_net_assets) filter (where pct_of_net_assets <> 0), 2) as pct_sum_nonzero
         , count(*) filter (where abs(pct_of_net_assets) > 25) as rows_above_25
    from int_observation
    group by all
    having count(pct_of_net_assets) > 0
)
select cik, report_date, rows, nonzero, pct_sum, rows_above_25
     , case when pct_sum < 50 or pct_sum > 250 then 'fail' when rows_above_25 > 0 then 'warn' else 'pass' end as a07_50_250
     , case when nonzero < 5 then 'skip' when pct_sum_nonzero > 225 then 'high_pct_sum' when pct_sum_nonzero < 50 then 'low_pct_sum'
            else 'ok' end as pct01_above_225
     , case when pct_sum < 50 or pct_sum > 400 then 'fail' else 'pass' end as f22_50_400
from s
order by cik, report_date
