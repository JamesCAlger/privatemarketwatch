-- (baseline_ prefix: measured on the five funds, left out of the CI fixture build, which does not build the marts.)
-- Text slice I task I8: fund-dates whose industry shares (int_industry_fund_period_share, a non-zero denominator) have no row in
-- fact_fund_period, so the mart cannot carry them. The mart's grain comes from production's positions and the filed financials
-- (tests/fact_fund_period_grain_unchanged.sql); a quarter production has not built and the financials file does not hold is not
-- in it. Same cause and same fund-dates as tests/baseline_fact_fund_period_blocks_outside.sql, but its own ceiling var
-- fact_fund_period_industry_shares_outside_max (task I9, 2026-12-07; keyed by cik; a missing key is 0), so a later change to the
-- blocks ceiling cannot move this one. Measured on the 2026-12-07 build: 2026-09-30 of three funds
-- (scripts/text/q_i8_4_shares_outside.sql). A row only ABOVE the ceiling, so a WARN means a rise.
{{ config(severity='warn', warn_if='>0') }}
with ceiling as (
    select * from (values ('-', 0)
    {% for k, v in var('fact_fund_period_industry_shares_outside_max', {}).items() %}, ('{{ k }}', {{ v }}){% endfor %}
    ) t(cik, ceiling)
)

, outside as (
    select s.cik, s.report_date
    from {{ ref('int_industry_fund_period_share') }} s
    anti join {{ ref('fact_fund_period') }} f on f.cik = s.cik and f.report_date = s.report_date
    where s.fair_value_abs <> 0
)

select o.cik, count(*) as fund_dates, list(o.report_date order by o.report_date) as report_dates
    , coalesce(any_value(ce.ceiling), 0) as ceiling
from outside o
left join ceiling ce on ce.cik = o.cik
group by o.cik
having count(*) > coalesce(any_value(ce.ceiling), 0)
