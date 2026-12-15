-- Slice 6 S4a (2026-12-14; design note A.7 item 5): the rows the spread reading rules decide, per model, fund and decision, PINNED to
-- the exact count in dbt_project.yml (var spread_reading_rule_pin, key model|cik|decision). Fails on any difference in either
-- direction and on a model, fund and decision with rows and no pin. A pin records what the rules decide on today's build; it is changed
-- only with the cause of the change (a new quarter, a new text rule that reads a printed total). Error. Tagged baseline_ceiling so the
-- CI fixture build leaves it out: its pins are measured on the real data.
{{ config(tags=['baseline_ceiling']) }}
{%- set pins = var('spread_reading_rule_pin', {}) %}

with measured as (
    select 'int_spread_printed_total|' || cik || '|' || decision as pin_key, count(*) as n
    from {{ ref('int_spread_printed_total') }}
    where decision <> 'unresolved'
    group by 1
    union all
    select 'int_spread_pik_only_absent|' || cik || '|absent', count(*)
    from {{ ref('int_spread_pik_only_absent') }}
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
