-- Slice I task I7: the ten largest differing (industry_text, production's extracted_industry) pairs per fund (status differ, only_here or
-- only_production; an empty side shown as '(empty)'), with the cause.
with p as (
    select cik, coalesce(value_here, '(empty)') as value_here, coalesce(value_production, '(empty)') as value_production, cause
        , count(*) as n
    from main.cmp_industry
    where field = 'industry_text' and status in ('differ', 'only_here', 'only_production')
    group by all
)
select * from p
qualify row_number() over (partition by cik order by n desc, value_here, value_production) <= 10
order by cik, n desc
