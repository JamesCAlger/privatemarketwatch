-- (baseline_ prefix: measured on the five funds, left out of the CI fixture build like the other baselines.)
-- Totals slice T5: blocks with no membership (int_block membership_status no_membership) per fund, at or under var
-- block_no_membership_max (keyed by cik; a fund with no key has ceiling 0). Measured 2026-11-30 by the T5 acceptance run
-- (scripts/totals/q_t5_acceptance.sql, part no_membership): layouts the layout rules do not describe, mostly in holdout
-- filings (reasons in dbt_project.yml). T6 gives one finding per fund and layout. Fails the build above the ceiling; a
-- count may fall.
with ceiling as (
    select * from (values ('-', 0)
    {% for k, v in var('block_no_membership_max', {}).items() %}, ('{{ k }}', {{ v }}){% endfor %}
    ) t(cik, ceiling)
)
select b.cik, count(*) as blocks, coalesce(any_value(ce.ceiling), 0) as ceiling
from {{ ref('int_block') }} b
left join ceiling ce on ce.cik = b.cik
where b.membership_status = 'no_membership'
group by b.cik
having count(*) > coalesce(any_value(ce.ceiling), 0)
