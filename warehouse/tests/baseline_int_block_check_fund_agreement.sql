-- (baseline_ prefix: measured on the five funds, left out of the CI fixture build like the other baselines; it also reads
-- fact_fund_period, which the fixture does not build.)
-- Totals slice T6: the fund-total block against today's fund-level check, per fund and report date where both exist
-- (fact_fund_period has a filed total and int_block_check has blocks for the date).
--   Fund-total block: a block of the filing's first schedule whose printed value equals the filed total investments
--   (fact_fund_period.investments_at_fair_value_filed). It ties when its status is ties (0 printing units).
--   Fund check: fact_fund_period's published-vs-filed comparison on its basis (difference_to_filed_on_basis, cash rows
--   out when the filed total leaves them out); it ties within var reconcile_tolerance.
-- Kinds (fix round 1, review Important 2):
--   disagree                          one ties, the other does not
--   candidates_differ                 two or more candidate blocks with different statuses (none is chosen)
--   unresolved_total_row              no candidate block, but a printed total row of the first schedule equals the filed
--                                     total: its context is not an aggregate block (int_page_total_row status other than
--                                     aggregate, or a twin), so nothing sums it
--   printed_total_differs_from_filed  no printed total row of the first schedule equals the filed total at all
-- Var block_fund_agreement_max (cik -> kind -> count; a missing key is 0). Measured 2026-11-30 with
-- scripts/totals/q_t6_7_fund_agreement.sql; every row is explained in docs/baseline_totals_2026-11-30.md, section T6.
-- The two checks differ in basis (printed rows above the total against published rows) and in tolerance (0 printing units
-- against reconcile_tolerance dollars), so they can disagree with both right. Severity warn while any row remains;
-- over_ceiling marks a fund and kind above its measured ceiling.
-- Final fix wave (ruling 26, 2026-12-01): a row only ABOVE the ceiling (having), the pattern of
-- tests/int_text_class_held_fund_ceiling.sql, so a WARN means a rise. Before, every fund with any such block was a row
-- and the build warned all the time (over_ceiling was only a column). The text above saying "warn while any row
-- remains" describes the test before this change.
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
    select c.cik, c.report_date, count(*) as candidates, count(distinct c.status) as statuses
        , any_value(c.status) as status
    from {{ ref('int_block_check') }} c
    join fund f on f.cik = c.cik and f.report_date = c.report_date and c.filed_value = f.filed_total
    where c.schedule_seq = 1
    group by 1, 2
)

, printed_total as (
    select distinct t.cik, t.report_date
    from {{ ref('int_page_total_row') }} t
    join fund f on f.cik = t.cik and f.report_date = t.report_date and t.printed_fair_value = f.filed_total
    where t.schedule_seq = 1
)

, compared as (
    select f.cik, f.report_date
        , case when b.cik is null and p.cik is not null then 'unresolved_total_row'
               when b.cik is null then 'printed_total_differs_from_filed'
               when b.statuses > 1 then 'candidates_differ'
               when (b.status = 'ties') <> f.fund_ties then 'disagree' end as kind
    from fund f
    left join total_block b on b.cik = f.cik and b.report_date = f.report_date
    left join printed_total p on p.cik = f.cik and p.report_date = f.report_date
    where exists (select 1 from {{ ref('int_block_check') }} c where c.cik = f.cik and c.report_date = f.report_date)
)

select c.cik, c.kind, count(*) as fund_quarters, list(c.report_date order by c.report_date) as report_dates
    , coalesce(any_value(ce.ceiling), 0) as ceiling, count(*) > coalesce(any_value(ce.ceiling), 0) as over_ceiling
from compared c
left join ceiling ce on ce.cik = c.cik and ce.kind = c.kind
where c.kind is not null
group by c.cik, c.kind
having count(*) > coalesce(any_value(ce.ceiling), 0)
