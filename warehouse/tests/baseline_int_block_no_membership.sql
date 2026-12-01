-- (baseline_ prefix: measured on the five funds, left out of the CI fixture build like the other baselines.)
-- Totals slice T5: blocks with no membership (int_block membership_status no_membership) per fund, beside var
-- block_no_membership_max (keyed by cik; a fund with no key has ceiling 0). Measured 2026-11-30 after fix round 1 (the
-- fallback of controller ruling 17) with scripts/totals/q_t5_acceptance.sql (part no_membership): layouts the layout rules
-- do not describe, all in holdout filings (reasons in dbt_project.yml). T6 gives one finding per fund and layout.
-- Fix round 1 (review minor 2): severity warn, and every fund with a block of no membership is a row, so the build's WARN
-- count shows them while any remain; over_ceiling marks a fund above its measured ceiling (a rise to look at).
-- Final fix wave (ruling 26, 2026-12-01): a row only ABOVE the ceiling (having), the pattern of
-- tests/int_text_class_held_fund_ceiling.sql, so a WARN means a rise. Before, every fund with any such block was a row
-- and the build warned all the time (over_ceiling was only a column). The text above saying "warn while any row
-- remains" describes the test before this change.
{{ config(severity='warn', warn_if='>0') }}
with ceiling as (
    select * from (values ('-', 0)
    {% for k, v in var('block_no_membership_max', {}).items() %}, ('{{ k }}', {{ v }}){% endfor %}
    ) t(cik, ceiling)
)
select b.cik, count(*) as blocks, coalesce(any_value(ce.ceiling), 0) as ceiling
    , count(*) > coalesce(any_value(ce.ceiling), 0) as over_ceiling
from {{ ref('int_block') }} b
left join ceiling ce on ce.cik = b.cik
where b.membership_status = 'no_membership'
group by b.cik
having count(*) > coalesce(any_value(ce.ceiling), 0)
