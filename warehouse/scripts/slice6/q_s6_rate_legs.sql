-- Slice 6 S6 (2026-12-14): the legs check on the final values. Rows of int_rate_legs_detail per fund (the check: all three legs hold a
-- value), and for the record the rows where the PIK rate holds no value and the cash leg is not the all-in rate (owner ruling A of
-- 2026-11-23: PIK absent counts as zero; not part of the check). Read-only.
select 'check' as part, cik, count(*) as rows from int_rate_legs_detail group by all
union all
select 'pik absent, cash not all-in', cik, count(*)
from int_observation
where interest_rate is not null and interest_rate_cash is not null and pik_rate is null and abs(interest_rate_cash - interest_rate) > 1e-9
group by all
union all
select 'positions with all three legs', cik, count(*)
from int_observation where interest_rate is not null and interest_rate_cash is not null and pik_rate is not null group by all
order by 1, 2
