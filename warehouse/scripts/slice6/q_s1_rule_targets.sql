-- Slice 6 S1: reading rules by target and action (stg_reading_rule), funds, an example parameter.
select target, action, count(*) as n, count(distinct cik) as funds, string_agg(distinct cik, ',') as ciks
     , left(any_value(parameter), 80) as example
from main.stg_reading_rule group by all order by 1, 2
