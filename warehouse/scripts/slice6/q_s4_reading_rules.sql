-- Slice 6 S4 design: the rate readings each fund declares (wrapper copies, stg_reading_rule), with their dates.
-- Read-only.
select cik, action, valid_from, valid_to, count(*) as n_rows
from main.stg_reading_rule
where action in ('pik_only_is_coupon', 'pik_only_is_margin', 'printed_margin_cash_plus_pik', 'rate_is_all_in',
                 'rate_is_cash_leg')
group by all
order by 1, 2, 3
