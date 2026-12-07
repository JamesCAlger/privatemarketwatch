-- Slice I task I5b: per fund, published positions (all quarters) by company_status (int_industry_company_gics), with the hit
-- share. The no_cache_entry column is what the ceiling company_gics_no_cache_entry_max holds.
select cik
    , count(*) as positions
    , count(*) filter (where company_status = 'hit') as hit
    , count(*) filter (where company_status = 'not_gics') as not_gics
    , count(*) filter (where company_status = 'no_cache_entry') as no_cache_entry
    , count(*) filter (where company_status = 'no_issuer_name') as no_issuer_name
    , round(100.0 * count(*) filter (where company_status = 'hit') / count(*), 1) as hit_pct
    , count(distinct company_name_key) as keys
    , count(distinct company_name_key) filter (where company_status = 'no_cache_entry') as keys_no_cache_entry
from main.int_industry_company_gics
group by rollup (cik)
order by cik nulls last
