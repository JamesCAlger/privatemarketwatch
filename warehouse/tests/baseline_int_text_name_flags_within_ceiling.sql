-- Text slice L task L7: the name flags N6, N7, N8, N9 and N10, failures per fund and constraint, against the ceilings of var name_flag_max
-- (dbt_project.yml; the reason for each ceiling is written there). Measured 2026-11-28 in scripts/text/q_l7_constraint_by_fund.sql. Each
-- row returned is a fund and constraint over its ceiling: a flag that is new. A flag blocks nothing and changes no value. A baseline
-- test (ceilings are measured on the five funds' real data; not run in the CI fixture).
{% set ns = namespace(first=true) %}
with ceiling as (
    {% for c in var('name_flag_max') %}
    {% for cik in var('name_flag_max')[c] %}
    {% if not ns.first %}union all{% endif %}
    {% set ns.first = false %}
    select '{{ c }}' as constraint_name, '{{ cik }}' as cik, {{ var('name_flag_max')[c][cik] }} as max_rows
    {% endfor %}
    {% endfor %}
)

, found as (
    select constraint_name, cik, count(*) as n_fail
    from {{ ref('int_text_name_constraint') }}
    where result = 'fail' and constraint_name in ('N6_debt_instrument_facts', 'N7_equity_instrument_no_spread', 'N8_carried_issuer_label'
                                                  , 'N9_head_is_headings', 'N10_issuer_text_clean')
    group by 1, 2
)

select f.constraint_name, f.cik, f.n_fail, coalesce(c.max_rows, 0) as max_rows
from found f
left join ceiling c on c.constraint_name = f.constraint_name and c.cik = f.cik
where f.n_fail > coalesce(c.max_rows, 0)
