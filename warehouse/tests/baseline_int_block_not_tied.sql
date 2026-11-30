-- (baseline_ prefix: measured on the five funds, left out of the CI fixture build like the other baselines.)
-- Totals slice T6: blocks of status not_tied (int_block_check, tolerance 0 printing units, printed basis) per fund, beside
-- var block_not_tied_max (keyed by cik; a fund with no key has ceiling 0). Measured 2026-11-30 with
-- scripts/totals/q_t6_4_status.sql. Each block is a finding (int_block_finding, block_not_tied); the reasons known for them
-- are in docs/baseline_totals_2026-11-30.md, section T6. Severity warn while any row remains; over_ceiling marks a fund
-- above its measured ceiling (a rise to look at), as tests/baseline_int_block_no_membership.sql does.
{{ config(severity='warn', warn_if='>0') }}
with ceiling as (
    select * from (values ('-', 0)
    {% for k, v in var('block_not_tied_max', {}).items() %}, ('{{ k }}', {{ v }}){% endfor %}
    ) t(cik, ceiling)
)
select c.cik, count(*) as blocks, coalesce(any_value(ce.ceiling), 0) as ceiling
    , count(*) > coalesce(any_value(ce.ceiling), 0) as over_ceiling
from {{ ref('int_block_check') }} c
left join ceiling ce on ce.cik = c.cik
where c.status = 'not_tied'
group by c.cik
