-- Task I8: per fund, at its latest report date in fact_fund_period that carries industry shares: the shares as the mart holds them
-- (pct of published absolute fair value, int_row_coverage basis), with coverage_share_in_tied_block beside. A later warehouse
-- quarter outside the mart's grain is in q_i8_4_shares_outside.sql.
with latest as (
    select cik, max(report_date) as report_date from main.fact_fund_period where industry_share_printed is not null group by 1
)

select f.cik, f.report_date
    , round(100 * f.industry_share_printed, 2) as printed_pct
    , round(100 * f.industry_share_filled, 2) as filled_pct
    , round(100 * f.industry_share_checked, 2) as checked_pct
    , round(100 * f.industry_share_checked_label, 2) as checked_label_pct
    , round(100 * f.industry_share_checked_member_string, 2) as checked_member_string_pct
    , round(100 * f.industry_share_checked_member_rule, 2) as checked_member_rule_pct
    , round(100 * f.industry_share_text_sector, 2) as text_sector_pct
    , round(100 * f.industry_share_company_sector, 2) as company_sector_pct
    , round(100 * f.coverage_share_in_tied_block, 2) as in_tied_block_pct
from main.fact_fund_period f
join latest l on l.cik = f.cik and l.report_date = f.report_date
order by 1
