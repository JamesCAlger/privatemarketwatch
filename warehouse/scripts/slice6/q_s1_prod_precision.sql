-- Slice 6 S1: production's maturity per fund (stg_holdings, the five funds): precision, source, and whether a
-- month-precision date is the last day of its month. What the comparison will read on production's side.
select cik, maturity_precision, maturity_date_source
     , count(*) as rows_
     , count(*) filter (where try_cast(maturity_date as date) is not null) as with_date
     , count(*) filter (where try_cast(maturity_date as date) = last_day(try_cast(maturity_date as date))) as last_day_of_month
from main.stg_holdings
where cik in ('0001803498','0001812554','0001287750','0001838126','0001837532')
group by all order by 1, rows_ desc
