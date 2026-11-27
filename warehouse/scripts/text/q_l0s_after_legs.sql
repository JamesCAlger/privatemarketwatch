-- Text slice L task L0, AFTER only (needs spread_cash): the three spread fields by fund and total status, and how a row
-- with only a cash margin is told from a row whose PIK margin was not read: pik_spread_status not_printed (no PIK margin
-- printed) against any other status (printed, not applied). Read-only.
select cik, spread_status, spread_cash_status, pik_spread_status
    , count(*) as positions
    , count(*) filter (where spread is not null) as spread_read
    , count(*) filter (where spread_cash is not null) as spread_cash_read
    , count(*) filter (where pik_spread is not null) as pik_spread_read
    , count(*) filter (where spread_cash is not null and pik_spread is not null) as both_legs
    , count(*) filter (where spread_cash is not null and pik_spread is null) as cash_only_pik_null
    , count(*) filter (where pik_spread = 0 or spread_cash = 0) as a_leg_is_zero
from int_text_rate_read
where spread_status <> 'not_printed' or pik_spread_status <> 'not_printed' or spread_cash_status <> 'not_printed'
group by all order by 1, 2, 3, 4
