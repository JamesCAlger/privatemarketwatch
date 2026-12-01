-- Totals slice T10: the reconciliation columns leave the grain of fact_fund_period unchanged. Error, ceiling 0.
-- tests/fact_fund_period_grain.sql checks one row per fund and report date; this checks the SET of (fund, date) is exactly
-- the grain's definition, so a join added for the new columns can neither add nor drop a fund-date: a date with
-- production positions (fact_observation) or a financials row (stg_fund_financials) at a report date of dim_date.
with grain as (
    select cik, report_date from {{ ref('fact_observation') }}
    union
    select cik, report_date from {{ ref('stg_fund_financials') }}
    where report_date in (select report_date from {{ ref('dim_date') }})
)

, mart as (
    select cik, report_date, count(*) as n from {{ ref('fact_fund_period') }} group by 1, 2
)

select coalesce(g.cik, m.cik) as cik, coalesce(g.report_date, m.report_date) as report_date, m.n as mart_rows
    , g.cik is not null as in_grain
from grain g
full join mart m on m.cik = g.cik and m.report_date = g.report_date
where g.cik is null or m.n is distinct from 1
