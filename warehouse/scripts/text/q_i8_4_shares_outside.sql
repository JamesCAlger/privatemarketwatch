-- Task I8: fund-dates of int_industry_fund_period_share (non-zero denominator) with no row in fact_fund_period: their shares are
-- not in the mart. Positions and absolute fair value from int_row_coverage, with the shares.
select s.cik, s.report_date
    , (select count(*) from main.int_row_coverage c where c.cik = s.cik and c.report_date = s.report_date) as positions
    , round(s.fair_value_abs / 1e6, 1) as fv_abs_musd
    , round(100 * s.industry_share_printed, 2) as printed_pct
    , round(100 * s.industry_share_checked, 2) as checked_pct
    , round(100 * s.industry_share_checked_member_string, 2) as checked_member_string_pct
from main.int_industry_fund_period_share s
anti join main.fact_fund_period f on f.cik = s.cik and f.report_date = s.report_date
where s.fair_value_abs <> 0
order by 1, 2
