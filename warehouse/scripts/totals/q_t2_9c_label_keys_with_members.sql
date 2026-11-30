-- Task T2 fix round 1 (ruling 10): label and sum aggregates (rules 4 to 6) whose block key now carries other members
-- (the key changed), per fund and recognised_by, with an example key. Read-only.
select cik, recognised_by, count(*) as with_members, any_value(block_key) as example
from int_aggregate
where role_rule in (4, 5, 6) and block_key like '%label:%|%'
group by 1, 2 order by 1, 2
