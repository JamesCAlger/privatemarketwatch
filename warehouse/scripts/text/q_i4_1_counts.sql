-- Text slice I task I4: int_industry_freshness per fund and change_kind: rows, issuers (rename rows count the issuers in the rename),
-- positions before and after. The issuer_moved counts are the ceilings industry_freshness_moved_max.
select cik, change_kind, count(*) as rows_listed, sum(issuers) as issuers, sum(positions_before) as positions_before
    , sum(positions_after) as positions_after
from main.int_industry_freshness
group by 1, 2
order by 1, 2
