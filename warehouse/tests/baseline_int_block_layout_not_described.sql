-- (baseline_ prefix: measured on the five funds, left out of the CI fixture build like the other baselines.)
-- Totals slice T6: layout_not_described findings (int_block_finding: one per fund and layout over the blocks of status
-- no_membership, owner answer 1) per fund, beside var block_layout_findings_max (keyed by cik; a fund with no key has
-- ceiling 0). Measured 2026-11-30 with scripts/totals/q_t6_10_findings.sql. The blocks under them are counted by
-- tests/baseline_int_block_no_membership.sql. Severity warn while any row remains; over_ceiling marks a rise.
{{ config(severity='warn', warn_if='>0') }}
with ceiling as (
    select * from (values ('-', 0)
    {% for k, v in var('block_layout_findings_max', {}).items() %}, ('{{ k }}', {{ v }}){% endfor %}
    ) t(cik, ceiling)
)
select f.cik, count(*) as layouts, sum(f.blocks) as blocks, coalesce(any_value(ce.ceiling), 0) as ceiling
    , count(*) > coalesce(any_value(ce.ceiling), 0) as over_ceiling
from {{ ref('int_block_finding') }} f
left join ceiling ce on ce.cik = f.cik
where f.finding_kind = 'layout_not_described'
group by f.cik
