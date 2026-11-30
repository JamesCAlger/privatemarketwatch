-- C9 R2: the PIK-only reading rules loaded per fund (stg_reading_rule, actions pik_only_is_coupon / pik_only_is_margin), with their
-- dates, to know which reading each fund declares.
select cik, action, rule_id, valid_from, valid_to, count(*) n
from stg_reading_rule
where action in ('pik_only_is_coupon', 'pik_only_is_margin')
group by all order by 1, 2, 3
