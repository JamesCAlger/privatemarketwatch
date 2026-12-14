-- Slice 6 S1: int_field_read maturity_date states per fund (status, reason, nil), positions of every basis. Shows which
-- tag states the page read can meet (a nil tag beside a printed date, an unresolved tag).
select cik, status, coalesce(reason, '') as reason, is_nil, count(*) as n
from main.int_field_read where field = 'maturity_date' group by all order by 1, 2, 3
