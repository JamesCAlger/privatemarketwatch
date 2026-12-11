-- Task I8: per fund, all report dates pooled: each share as pooled numerator over pooled denominator (sum of share times
-- fair_value_abs over sum of fair_value_abs, int_industry_fund_period_share: the shares fact_fund_period carries).
select cik, count(*) as periods
    , round(100 * sum(industry_share_printed * fair_value_abs) / sum(fair_value_abs), 2) as printed_pct
    , round(100 * sum(industry_share_filled * fair_value_abs) / sum(fair_value_abs), 2) as filled_pct
    , round(100 * sum(industry_share_checked * fair_value_abs) / sum(fair_value_abs), 2) as checked_pct
    , round(100 * sum(industry_share_checked_label * fair_value_abs) / sum(fair_value_abs), 2) as checked_label_pct
    , round(100 * sum(industry_share_checked_member_string * fair_value_abs) / sum(fair_value_abs), 2) as checked_member_string_pct
    , round(100 * sum(industry_share_checked_member_rule * fair_value_abs) / sum(fair_value_abs), 2) as checked_member_rule_pct
    , round(100 * sum(industry_share_text_sector * fair_value_abs) / sum(fair_value_abs), 2) as text_sector_pct
    , round(100 * sum(industry_share_company_sector * fair_value_abs) / sum(fair_value_abs), 2) as company_sector_pct
from main.int_industry_fund_period_share
where fair_value_abs > 0
group by 1
order by 1
