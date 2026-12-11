-- Text slice F tasks F4 and F6 (2026-12-10): the statuses against the fund's own stated share. Read only.
-- 1: per fund and measure, filings by check_status. 2: every row that is not tied.
select cik, measure, denominator, count(*) as filings
    , count(*) filter (where check_status = 'tied') as tied
    , count(*) filter (where check_status = 'not_tied') as not_tied
    , count(*) filter (where check_status = 'other_denominator') as other_denominator
    , count(*) filter (where check_status = 'no_denominator') as no_denominator
    , round(avg(abs(difference_pp)), 3) as mean_abs_diff_pp, round(max(abs(difference_pp)), 3) as max_abs_diff_pp
from int_position_status_check group by 1, 2, 3 order by 2, 1
;
select cik, report_date, measure, stated_pct, computed_pct, difference_pp, tolerance_pp, flagged_positions, check_status
from int_position_status_check where check_status <> 'tied' order by measure, cik, report_date
