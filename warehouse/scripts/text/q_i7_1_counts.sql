-- Slice I task I7: per fund and field, the rows of cmp_industry by status (all quarters): positions, compared (status not
-- not_compared), agree, differ, only_here, only_production, both_empty, not_compared, and of the differences the not_yet_explained.
select cik, field
    , count(*) as positions
    , count(*) filter (where status <> 'not_compared') as compared
    , count(*) filter (where status = 'agree') as agree
    , count(*) filter (where status = 'differ') as differ
    , count(*) filter (where status = 'only_here') as only_here
    , count(*) filter (where status = 'only_production') as only_production
    , count(*) filter (where status = 'both_empty') as both_empty
    , count(*) filter (where status = 'not_compared') as not_compared
    , count(*) filter (where cause = 'not_yet_explained') as not_yet_explained
from main.cmp_industry
group by 1, 2
order by 1, case field when 'industry_text' then 1 when 'industry_filled' then 2 when 'sector' then 3 when 'industry_group' then 4
    when 'sub_industry' then 5 else 6 end
