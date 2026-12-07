-- Text slice I task I5: in the GICS list (seed gics_hierarchy), each child has one parent: an industry sits under one industry
-- group, an industry group under one sector. Ceiling 0, error. (Each sub-industry has one row: the seed's unique test.)
select 'industry' as level, industry as name, count(distinct industry_group) as parents
from {{ ref('gics_hierarchy') }}
group by industry
having count(distinct industry_group) > 1
union all
select 'industry_group', industry_group, count(distinct sector)
from {{ ref('gics_hierarchy') }}
group by industry_group
having count(distinct sector) > 1
