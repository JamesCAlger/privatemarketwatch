-- Slice 6 S2 (2026-12-14; spec 2.8): every value of int_observation_field (value not empty) names a rule or a correction (rule_id or
-- correction_id not null). Some source models hold no rule id for their values (measured 2026-12-14, docs/s2_s3_observation_built.md):
-- those values are an explicit exception, counted per source model and field and PINNED to the exact count in dbt_project.yml (var
-- observation_value_without_rule_pin, each key with its reason). The test fails when a count differs from its pin in either direction,
-- and when a source and field with such values has no pin. A pin is a record of a gap, not a ceiling: it is changed only with the cause
-- of the change. Returns one row per difference. Error. Tagged baseline_ceiling so the CI fixture build leaves it out: its pins are
-- measured on the real data, as the baseline tests' ceilings are.
{{ config(tags=['baseline_ceiling']) }}
{%- set pins = var('observation_value_without_rule_pin', {}) %}

with measured as (
    select source_model || '|' || field as pin_key, count(*) as n
    from {{ ref('int_observation_field') }}
    where value is not null and rule_id is null and correction_id is null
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
