-- Text slice I task I5b (2026-12-07): production's company sector cache (data/output/company_gics_cache.csv, read only), typed.
-- One row per company_name_norm, the key production looks a normalised issuer name up by (macro company_name_key reproduces
-- that normalisation). Types only, no logic, except: a key held more than once keeps its latest row by timestamp (then the
-- lowest sub-industry, so the choice does not depend on file order). The file held no key twice when measured
-- (scripts/text/q_i5b_1_cache_profile.sql). 'Other' and any other value that is not a GICS sub-industry are kept as they are;
-- int_industry_company_gics marks them not_gics.
select
    company_name_norm
    , gics_sub_industry
    , confidence
    , source
    , cast("timestamp" as timestamptz) as cached_at
from {{ source('pipeline', 'company_gics_cache') }}
where coalesce(company_name_norm, '') <> ''
qualify row_number() over (
    partition by company_name_norm order by cast("timestamp" as timestamptz) desc nulls last, gics_sub_industry
) = 1
