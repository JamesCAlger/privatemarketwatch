-- Slice I task I7: the ten largest differing (this layer's value, production's value) pairs per fund, over every field, where both sides
-- hold a value (status differ; one-sided rows are counted by cause in q_i7_2), with the field and the cause.
with p as (
    select cik, field, coalesce(value_here, '(empty)') as value_here, coalesce(value_production, '(empty)') as value_production, cause
        , count(*) as n
    from main.cmp_industry
    where status = 'differ'
    group by all
)
select cik, field, value_here, value_production, cause, n
from p
qualify row_number() over (partition by cik order by n desc, field, value_here, value_production) <= 10
order by cik, n desc, field
