-- Slice 6 S6 (2026-12-14; plan S6, check "negative value"; owner ruling 2026-12-14: the unfunded-commitment patterns are excused):
-- one row per published position and group, on the final values (int_observation). A position can be in more than one group.
--   fair_value_negative_cost_positive   fair value below 0 and cost above 0
--   cost_negative_fair_value_positive   cost below 0 and fair value above 0
--     Excused, and so in neither group (owner): both below 0; a negative fair value with zero or no cost; a negative cost with zero or
--     no fair value. These are the unfunded-commitment patterns.
--   principal_out_of_range              production's fmt_principal_amount (scripts/shadow_weak_engine.py:81-82): a principal below 0,
--                                       or above var check_principal_max where its currency is US dollars or not stated
--   principal_usd_out_of_range          production's fmt_principal_amount_usd (shadow_weak_engine.py:83): a principal in dollars
--                                       below 0 or above var check_principal_max
-- The rows behind int_negative_value_finding_draft. Reads the warehouse's own final values only.
{% set pmax = var('check_principal_max') %}
with o as (
    select accession, context_id, cik, report_date, fair_value, cost, principal_amount, principal_amount_usd, principal_amount_currency
    from {{ ref('int_observation') }}
)

, flagged as (
    select o.*, g.group_id
    from o
    cross join lateral (values
        ('fair_value_negative_cost_positive', o.fair_value < 0 and o.cost > 0),
        ('cost_negative_fair_value_positive', o.cost < 0 and o.fair_value > 0),
        ('principal_out_of_range', o.principal_amount < 0
            or (o.principal_amount > {{ pmax }} and upper(trim(coalesce(o.principal_amount_currency, ''))) in ('', 'USD'))),
        ('principal_usd_out_of_range', o.principal_amount_usd < 0 or o.principal_amount_usd > {{ pmax }})
    ) g(group_id, holds)
    where coalesce(g.holds, false)
)

select
    accession
    , context_id
    , cik
    , report_date
    , group_id
    , fair_value
    , cost
    , principal_amount
    , principal_amount_usd
    , principal_amount_currency
    , 'fair value ' || coalesce(cast(fair_value as varchar), '-') || ' cost ' || coalesce(cast(cost as varchar), '-')
      || ' principal ' || coalesce(cast(principal_amount as varchar), '-') || ' ' || coalesce(principal_amount_currency, '')
      || ' | ' || accession || ' ' || context_id as example
from flagged
