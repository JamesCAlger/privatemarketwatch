-- Slice 6 S6a (2026-12-14): the positions the page-over-tag reading rule decides, per fund and reason (cik|reason), PINNED to the exact
-- count in dbt_project.yml (var rate_page_over_tag_pin). Fails on any difference in either direction and on a fund and reason with rows
-- and no pin. A pin records what the rule decides on today's build; change it only with the cause (a new quarter, a new
-- rate_printed_wins rule, a new text rule that reads an all-in rate). Error. Tagged baseline_ceiling so the CI fixture build leaves it
-- out: its pins are measured on the real data.
{{ config(tags=['baseline_ceiling']) }}
{%- set pins = var('rate_page_over_tag_pin', {}) %}

with measured as (
    select cik || '|' || reason as pin_key, count(*) as n
    from {{ ref('int_rate_page_over_tag') }}
    where decision = 'page'
    group by 1
)

, pinned as (
    select * from (values
    {%- for key, n in pins.items() %}
        ('{{ key }}', {{ n }}){{ ',' if not loop.last }}
    {%- else %}
        (null::varchar, null::bigint)
    {%- endfor %}
    ) t(pin_key, n)
    where pin_key is not null
)

select coalesce(m.pin_key, p.pin_key) as pin_key, coalesce(m.n, 0) as measured, p.n as pinned
from measured m
full outer join pinned p on p.pin_key = m.pin_key
where coalesce(m.n, 0) <> coalesce(p.n, -1)
