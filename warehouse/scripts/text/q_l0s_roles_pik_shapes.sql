-- Text slice L task L0: accepted rate_role rules whose shape prints PIK, by role (which shapes give a PIK margin,
-- which a PIK rate). Rules are rows of int_text_rate_rule. Read-only. Agreement with rules is not correctness.
select cik, role, count(*) as rules, count(distinct shape) as shapes
    , string_agg(distinct shape, ' | ') filter (where upper(shape) like '%PIK%') as pik_shapes
from int_text_rate_rule
where action = 'rate_role' and role in ('pik_spread_pct', 'pik_rate_pct', 'spread_pct', 'spread_bps')
group by all
order by 1, 2
