-- Text slice I task I5b (2026-12-07): the company path. One row per position of int_industry_read (published after corrections,
-- all quarters): (accession, context_id). The company's sector as production's company cache holds it (stg_company_gics, read
-- from data/output/company_gics_cache.csv), looked up by the issuer the warehouse reads (int_industry_read.issuer) through
-- macro company_name_key, a SQL copy of production's name normalisation. A separate set of columns beside the text path
-- (int_industry_gics, text_gics_*), never merged into it; int_industry_read and int_industry_gics do not read this model or
-- the cache (pytests/test_text_models_no_production.py).
--   company_status   hit (the cache holds the key with a GICS sub-industry), not_gics (the cache holds the key with a value
--                    that is not a GICS sub-industry of the seed, such as 'Other': roll-ups null, the value kept in
--                    company_gics_cache_value), no_cache_entry (the exact key of the warehouse's issuer is not a cache key;
--                    counted per fund under a ceiling, test company_gics_no_cache_entry_fund_ceiling. Mostly the shape of the
--                    join, not a new company: the cache is keyed on production's as-filed names with instruments and row
--                    numbers, which production reaches by lookups not reproduced here; scripts/text/q_i5b_15_miss_split.sql),
--                    no_issuer_name (no issuer, or an issuer whose key is empty)
--   company_gics_*   the cache's sub-industry and its industry, industry group and sector from the GICS seed (gics_hierarchy),
--                    on hit rows only
--   company_gics_source, company_gics_confidence  the cache row's source and confidence, on hit and not_gics rows. Source
--                    extracted_industry means the cache row was copied from a fund's printed industry, not read from the
--                    company: on those rows the company path is not independent of the text path.
-- Only the exact key is looked up: a cache key of another spelling is not matched, by prefix or otherwise. Production also tries
-- a short name, the name as filed and the entity canonical name when the issuer name misses; those are not reproduced.
with p as (
    select accession, context_id, cik, report_date, issuer, {{ company_name_key('issuer') }} as company_name_key
    from {{ ref('int_industry_read') }}
)

select
    p.accession
    , p.context_id
    , p.cik
    , p.report_date
    , p.issuer
    , p.company_name_key
    , case
        when p.company_name_key is null then 'no_issuer_name'
        when c.company_name_norm is null then 'no_cache_entry'
        when h.sub_industry is null then 'not_gics'
        else 'hit'
      end as company_status
    , c.gics_sub_industry as company_gics_cache_value
    , h.sub_industry as company_gics_sub_industry
    , h.industry as company_gics_industry
    , h.industry_group as company_gics_industry_group
    , h.sector as company_gics_sector
    , c.source as company_gics_source
    , c.confidence as company_gics_confidence
from p
left join {{ ref('stg_company_gics') }} c on c.company_name_norm = p.company_name_key
left join {{ ref('gics_hierarchy') }} h on h.sub_industry = c.gics_sub_industry
