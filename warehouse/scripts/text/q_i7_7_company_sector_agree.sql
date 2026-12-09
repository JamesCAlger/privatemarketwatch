-- Slice I task I7: company_sector agreement split by production_gics_path and by the company cache row's source (extracted_industry: a cache
-- row copied from a fund's printed industry, so agreement there compares text with text).
select cik, production_gics_path
    , count(*) filter (where status = 'agree') as agree
    , count(*) filter (where status = 'agree' and company_gics_source = 'extracted_industry') as agree_source_extracted_industry
    , count(*) filter (where status <> 'not_compared') as compared
from main.cmp_industry
where field = 'company_sector'
group by 1, 2
order by 1, 2
