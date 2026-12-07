-- Text slice I task I9 (2026-12-07): cmp_industry per fund and field: compared, agree, and not_yet_explained (all quarters).
-- Agreement with production is consistency, not correctness. Read-only.
select cik, field
    , count(*) filter (where status <> 'not_compared') as compared
    , count(*) filter (where status = 'agree') as agree
    , count(*) filter (where cause = 'not_yet_explained') as not_yet_explained
from main.cmp_industry
group by cik, field
order by cik, field
