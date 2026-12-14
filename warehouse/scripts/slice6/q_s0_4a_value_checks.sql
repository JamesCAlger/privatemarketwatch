-- Slice 6 S0 item 4a: today's count for the value checks on published positions, per fund.
with v as (
    select f.accession, f.context_id, f.cik, f.report_date
         , any_value(value) filter (where field = 'fair_value') as fair_value
         , any_value(value) filter (where field = 'cost') as cost
         , any_value(value) filter (where field = 'interest_rate') as interest_rate
         , any_value(value) filter (where field = 'interest_rate_cash') as interest_rate_cash
         , any_value(value) filter (where field = 'pik_rate') as pik_rate
         , any_value(value) filter (where field = 'spread') as spread
         , any_value(value) filter (where field = 'pct_of_net_assets') as pct
    from main.int_field_corrected f
    join main.int_row_corrected r using (accession, context_id)
    where r.is_published
    group by all
)
select cik
     , count(*) as positions
     , count(*) filter (where interest_rate < 0 or interest_rate > 40) as rate_out
     , count(*) filter (where interest_rate_cash < 0 or interest_rate_cash > 40) as cash_out
     , count(*) filter (where pik_rate < 0 or pik_rate > 40) as pik_out
     , count(*) filter (where spread < 0 or spread > 40) as spread_out
     , round(max(interest_rate), 2) as rate_max, round(max(spread), 2) as spread_max, round(min(spread), 2) as spread_min
     , count(*) filter (where fair_value < 0) as fv_negative
     , count(*) filter (where cost < 0) as cost_negative
     , count(*) filter (where cost > 0 and fair_value > 10 * cost) as fv_over_10x_cost
     , count(*) filter (where pct is not null) as pct_present
from v group by all order by 1
