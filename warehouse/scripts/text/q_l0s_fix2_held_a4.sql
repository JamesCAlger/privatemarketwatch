-- Text slice L task L0 fix round 2: the held rows of constraint A4_cash_margin_not_negative (spread_cash with the PIK part
-- beside it, and pik_spread), and every status the L0 fields can take after the round. Read-only.
select 'held' as what, cik, field, constraint_name, count(*) as n, min(value) as min_value, min(pik_part) as pik_part, min(cell_text) as example
from int_text_rate_held where constraint_name = 'A4_cash_margin_not_negative' group by all
union all
select 'status:' || spread_cash_status || '/' || pik_spread_status, cik, null, null, count(*), null, null, null
from int_text_rate_read where spread_cash_status like 'constraint%' or pik_spread_status like 'constraint%' or spread_cash_status like 'includes%'
group by all order by 1, 2
