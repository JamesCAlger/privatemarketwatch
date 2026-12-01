-- (baseline_ prefix: measured on the five funds, left out of the CI fixture build, which does not build the marts.)
-- Totals slice T10: fund-dates that have blocks in int_block_check but no row in fact_fund_period (the mart's grain comes
-- from production's positions and the filed financials; a quarter production has not built and the financials file
-- does not hold is not in it), per fund, beside var fact_fund_period_blocks_outside_max (keyed by cik; a missing key is
-- 0). Measured 2026-12-01 with scripts/totals/q_t10_0_dates.sql: 2026-09-30 of three funds. Their blocks are in
-- int_block_check and cmp_block (not_comparable) but not published in the mart. Severity warn while any row remains;
-- over_ceiling marks a fund above its measured ceiling.
-- Final fix wave (ruling 26, 2026-12-01): a row only ABOVE the ceiling (having), the pattern of
-- tests/int_text_class_held_fund_ceiling.sql, so a WARN means a rise. Before, every fund with any such block was a row
-- and the build warned all the time (over_ceiling was only a column). The text above saying "warn while any row
-- remains" describes the test before this change.
{{ config(severity='warn', warn_if='>0') }}
with ceiling as (
    select * from (values ('-', 0)
    {% for k, v in var('fact_fund_period_blocks_outside_max', {}).items() %}, ('{{ k }}', {{ v }}){% endfor %}
    ) t(cik, ceiling)
)

, outside as (
    select distinct c.cik, c.report_date
    from {{ ref('int_block_check') }} c
    anti join {{ ref('fact_fund_period') }} f on f.cik = c.cik and f.report_date = c.report_date
)

select o.cik, count(*) as fund_dates, list(o.report_date order by o.report_date) as report_dates
    , coalesce(any_value(ce.ceiling), 0) as ceiling, count(*) > coalesce(any_value(ce.ceiling), 0) as over_ceiling
from outside o
left join ceiling ce on ce.cik = o.cik
group by o.cik
having count(*) > coalesce(any_value(ce.ceiling), 0)
