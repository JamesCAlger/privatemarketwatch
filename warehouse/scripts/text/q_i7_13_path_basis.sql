-- Slice I task I7 (fix round 1): compared positions per fund by production_gics_path and its basis (field company_sector: one row per
-- position).
select cik, production_gics_path, production_gics_path_basis, count(*) as positions
from main.cmp_industry
where field = 'company_sector' and status <> 'not_compared'
group by all
order by all
