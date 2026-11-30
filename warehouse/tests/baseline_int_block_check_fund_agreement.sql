-- (baseline_ prefix: measured on the five funds, left out of the CI fixture build like the other baselines; it also reads
-- fact_fund_period, which the fixture does not build.)
-- Totals slice T6: the fund-total block against today's fund-level check, per fund and report date where both exist
-- (fact_fund_period has a filed total and int_block_check has blocks for the date).
--   Fund-total block: the block of the filing's first schedule whose printed value equals the filed total investments
--   (fact_fund_period.investments_at_fair_value_filed); with two such rows, the lower one on the page. It ties when its
--   status is ties (0 printing units).
--   Fund check: fact_fund_period's published-vs-filed comparison on its basis (difference_to_filed_on_basis, cash rows
--   out when the filed total leaves them out); it ties within var reconcile_tolerance.
-- Kinds: disagree (one ties, the other does not); no_fund_total_block (no printed block equals the filed total).
-- Var block_fund_agreement_max (cik -> kind -> count; a missing key is 0). Measured 2026-11-30 with
-- scripts/totals/q_t6_7_fund_agreement.sql; every row is explained in docs/baseline_totals_2026-11-30.md, section T6.
-- The two checks differ in basis (printed rows above the total against published rows) and in tolerance (0 printing units
-- against reconcile_tolerance dollars), so they can disagree with both right. Severity warn while any row remains;
-- over_ceiling marks a fund and kind above its measured ceiling.
{{ config(severity='warn', warn_if='>0') }}
with ceiling as (
    select * from (values ('-', '-', 0)
    {% for k, kinds in var('block_fund_agreement_max', {}).items() %}{% for kind, v in kinds.items() %}
        , ('{{ k }}', '{{ kind }}', {{ v }}){% endfor %}{% endfor %}
    ) t(cik, kind, ceiling)
)

, fund as (
    select cik, report_date, investments_at_fair_value_filed as filed_total
        , abs(difference_to_filed_on_basis) <= {{ var('reconcile_tolerance') }} as fund_ties
    from {{ ref('fact_fund_period') }}
    where investments_at_fair_value_filed is not null
)

, total_block as (
    select c.cik, c.report_date, arg_max(c.status, c.row_index) as status
    from {{ ref('int_block_check') }} c
    join fund f on f.cik = c.cik and f.report_date = c.report_date and c.filed_value = f.filed_total
    where c.schedule_seq = 1
    group by 1, 2
)

, compared as (
    select f.cik, f.report_date, f.fund_ties, b.status as block_status
        , case when b.status is null then 'no_fund_total_block'
               when (b.status = 'ties') <> f.fund_ties then 'disagree' end as kind
    from fund f
    left join total_block b on b.cik = f.cik and b.report_date = f.report_date
    where exists (select 1 from {{ ref('int_block_check') }} c where c.cik = f.cik and c.report_date = f.report_date)
)

select c.cik, c.kind, count(*) as fund_quarters, list(c.report_date order by c.report_date) as report_dates
    , coalesce(any_value(ce.ceiling), 0) as ceiling, count(*) > coalesce(any_value(ce.ceiling), 0) as over_ceiling
from compared c
left join ceiling ce on ce.cik = c.cik and ce.kind = c.kind
where c.kind is not null
group by c.cik, c.kind
