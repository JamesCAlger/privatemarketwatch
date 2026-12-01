-- Totals slice T2 baseline: twins per fund (int_aggregate.twin_of set) at or under the measured ceiling (var
-- aggregate_twin_max, keyed by cik; a fund not listed has ceiling 0; values and reasons in dbt_project.yml). Measured
-- 2026-11-30 in scripts/totals/q_t2_3_twins.sql. Each row returned is a fund over its ceiling: a new twin. A twin is
-- dropped from any later sum, so a rise must be looked at. Warn.
{{ config(severity='warn', warn_if='>0') }}
with ceiling as (
    select * from (values ('-', 0)
    {% for k, v in var('aggregate_twin_max', {}).items() %}, ('{{ k }}', {{ v }}){% endfor %}
    ) t(cik, ceiling)
)
select a.cik, count(*) as twins, coalesce(any_value(c.ceiling), 0) as ceiling
from {{ ref('int_aggregate') }} a
left join ceiling c on c.cik = a.cik
where a.twin_of is not null
group by a.cik
having count(*) > coalesce(any_value(c.ceiling), 0)
