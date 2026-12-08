-- Slice I final fix wave (F1, 2026-12-08): checked shares by route after the route order change, pct of published absolute fair
-- value (int_row_coverage basis). part 'latest': fact_fund_period at each fund's latest date carrying industry shares (as q_i8_2);
-- part 'pooled': int_industry_fund_period_share over all dates, pooled numerator over pooled denominator (as q_i8_3).
with latest as (
    select cik, max(report_date) as report_date from main.fact_fund_period where industry_share_printed is not null group by 1
)

select 'latest' as part, f.cik, cast(f.report_date as varchar) as dates
    , round(100 * f.industry_share_checked, 2) as checked_pct
    , round(100 * f.industry_share_checked_member_string, 2) as member_string_pct
    , round(100 * f.industry_share_checked_label, 2) as label_pct
    , round(100 * f.industry_share_checked_member_rule, 2) as member_rule_pct
from main.fact_fund_period f
join latest l on l.cik = f.cik and l.report_date = f.report_date
union all
select 'pooled', cik, cast(count(*) as varchar)
    , round(100 * sum(industry_share_checked * fair_value_abs) / sum(fair_value_abs), 2)
    , round(100 * sum(industry_share_checked_member_string * fair_value_abs) / sum(fair_value_abs), 2)
    , round(100 * sum(industry_share_checked_label * fair_value_abs) / sum(fair_value_abs), 2)
    , round(100 * sum(industry_share_checked_member_rule * fair_value_abs) / sum(fair_value_abs), 2)
from main.int_industry_fund_period_share
where fair_value_abs > 0
group by cik
order by 1, 2
