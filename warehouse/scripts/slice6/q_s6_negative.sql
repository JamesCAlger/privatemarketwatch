-- Slice 6 S6 (2026-12-14): the negative-value check. Part 1: every published position with a negative fair value or cost, per fund
-- and pattern, and whether the owner's ruling excuses the pattern (the unfunded-commitment patterns). Part 2: principal below 0 or above
-- 1e11 (production's fmt_principal_amount, its upper bound only in dollars or with no currency) and principal in dollars outside 0 to
-- 1e11, per fund. Read-only.
select 'negative' as part, cik
     , case when fair_value < 0 and cost < 0 then 'both negative'
            when fair_value < 0 and coalesce(cost, 0) = 0 then 'fair value negative, cost zero or none'
            when fair_value < 0 then 'fair value negative, cost positive'
            when cost < 0 and coalesce(fair_value, 0) = 0 then 'cost negative, fair value zero or none'
            else 'cost negative, fair value positive' end as pattern
     , case when (fair_value < 0 and cost > 0) or (cost < 0 and fair_value > 0) then 'flagged' else 'excused' end as outcome
     , count(*) as positions, round(sum(fair_value) / 1e6, 2) as fv_musd
from int_observation where fair_value < 0 or cost < 0 group by all
union all
select 'principal', cik, coalesce(principal_amount_currency, '(none)')
     , case when principal_amount < 0 then 'below 0'
            when principal_amount > 100000000000 and upper(trim(coalesce(principal_amount_currency, ''))) in ('', 'USD') then 'above 1e11, dollars'
            else 'above 1e11, other currency (not flagged)' end
     , count(*), round(sum(fair_value) / 1e6, 2)
from int_observation where principal_amount < 0 or principal_amount > 100000000000 group by all
union all
select 'principal usd', cik, null, case when principal_amount_usd < 0 then 'below 0' else 'above 1e11' end, count(*), round(sum(fair_value) / 1e6, 2)
from int_observation where principal_amount_usd < 0 or principal_amount_usd > 100000000000 group by all
order by 1, 2, 3, 4
