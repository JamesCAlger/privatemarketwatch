-- Text slice L task L0: positions where pik_spread is filled, and how pik_rate reads on them (for the owner's ruling;
-- pik_rate is not changed by L0). All positions of int_text_rate_read. Columns exist before and after L0. Read-only.
select cik
    , count(*) as pik_spread_rows
    , count(*) filter (where pik_rate is null) as pik_rate_null
    , count(*) filter (where pik_rate is not null and abs(pik_rate - pik_spread) <= 0.005) as pik_rate_equals_pik_spread
    , count(*) filter (where pik_rate is not null and abs(pik_rate - pik_spread) > 0.005) as pik_rate_differs
    , count(*) filter (where pik_rate_status = 'differs_from_tag') as pik_rate_differs_from_tag
    , count(*) filter (where is_published) as published
from int_text_rate_read
where pik_spread is not null
group by all order by 1
