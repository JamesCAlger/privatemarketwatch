-- (baseline_ prefix: measured on the five funds against production's build, left out of the CI fixture build, which has
-- no production rows.)
-- Totals slice T11: blocks where production does not tie and this layer does (cmp_block comparison
-- production_only_miss), per fund and computed cause (production_miss_cause), beside var
-- cmp_block_production_only_miss_max (cik -> cause -> count; a missing key is 0). Measured 2026-12-01 with
-- scripts/totals/q_t11_5_ceiling.sql; every block is listed in docs/baseline_totals_2026-11-30.md, section T11. Severity
-- warn while any row remains; over_ceiling marks a fund and cause above its measured ceiling (a rise to look at).
-- Final fix wave (ruling 26, 2026-12-01): a row only ABOVE the ceiling (having), the pattern of
-- tests/int_text_class_held_fund_ceiling.sql, so a WARN means a rise. Before, every fund with any such block was a row
-- and the build warned all the time (over_ceiling was only a column). The text above saying "warn while any row
-- remains" describes the test before this change.
{{ config(severity='warn', warn_if='>0') }}
with ceiling as (
    select * from (values ('-', '-', 0)
    {% for k, causes in var('cmp_block_production_only_miss_max', {}).items() %}{% for cause, v in causes.items() %}
        , ('{{ k }}', '{{ cause }}', {{ v }}){% endfor %}{% endfor %}
    ) t(cik, cause, ceiling)
)
select b.cik, b.production_miss_cause, count(*) as blocks
    , sum(abs(b.production_difference)) as abs_production_difference
    , coalesce(any_value(ce.ceiling), 0) as ceiling, count(*) > coalesce(any_value(ce.ceiling), 0) as over_ceiling
from {{ ref('cmp_block') }} b
left join ceiling ce on ce.cik = b.cik and ce.cause = b.production_miss_cause
where b.comparison = 'production_only_miss'
group by b.cik, b.production_miss_cause
having count(*) > coalesce(any_value(ce.ceiling), 0)
