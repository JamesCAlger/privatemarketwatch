-- Slice I task I7 (fix round 1): company_sector rows of production_company_path and production_company_value_not_reproduced per fund,
-- cause_detail and production_gics_path_basis, with the HPS-relevant split at 2025-09-30 (rows dated on or before that date).
select cik, cause, cause_detail, production_gics_path_basis, count(*) as n
    , count(*) filter (where report_date <= date '2025-09-30') as through_2025_09_30
from main.cmp_industry
where field = 'company_sector' and cause in ('production_company_path', 'production_company_value_not_reproduced')
group by all
order by all
