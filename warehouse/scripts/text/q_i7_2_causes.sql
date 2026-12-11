-- Slice I task I7: per fund, field, status and cause, the rows of cmp_industry that carry a cause (differ, only_here, only_production,
-- and not_compared with cause production_no_row).
select cik, field, status, cause, count(*) as n
from main.cmp_industry
where cause is not null
group by all
order by cik, field, status, n desc
