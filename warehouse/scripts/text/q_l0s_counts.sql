-- Text slice L task L0: positions with a spread read, by fund. Columns exist before and after L0 (spread is the cash
-- margin before, the total after). status counts by spread_status. Read-only.
select cik, spread_status, count(*) as positions, count(*) filter (where spread is not null) as spread_read
    , count(*) filter (where pik_spread is not null) as pik_spread_read
from int_text_rate_read
group by all order by 1, 2
