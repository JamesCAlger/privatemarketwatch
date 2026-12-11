-- Text slice I task I4: rows per fund, quarter and change_kind (where the changes sit in time).
select cik, report_date, change_kind, count(*) as rows_listed, sum(issuers) as issuers
from main.int_industry_freshness
group by 1, 2, 3
order by 1, 2, 3
