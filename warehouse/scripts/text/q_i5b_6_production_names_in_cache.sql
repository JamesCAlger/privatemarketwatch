-- Slice I task I5b: the key test on the names production itself classified. Production fills the cache with
-- _normalize_company_name(issuer_name) of its CORPORATE issuer names (pipeline/gics_classification.py _get_candidates), so the
-- SQL key of a production issuer name should be a cache key whenever production classified that name. Per issuer_category of
-- every fund's production rows (private_markets_holdings, read only here): distinct issuer names, and how many have their SQL key in
-- the cache (any value, 'Other' included). A miss is either a name production never classified (skip list, category, added
-- after the last LLM pass) or a key the SQL builds differently. Examples of CORPORATE misses follow in q_i5b_7. Run through
-- dbt show (the query calls the macro):
--   .venv/Scripts/dbt.exe show --profiles-dir . --no-version-check --inline "$(cat scripts/text/q_i5b_6_production_names_in_cache.sql)"
with n as (
    select distinct issuer_name, issuer_category from {{ source("pipeline", "private_markets_holdings") }} where issuer_name is not null
)
, k as (select n.*, {{ company_name_key('n.issuer_name') }} as k from n)
select issuer_category, count(*) as names
    , count(*) filter (where k is null) as empty_key
    , count(c.company_name_norm) as key_in_cache
    , round(100.0 * count(c.company_name_norm) / count(*), 2) as pct_in_cache
from k left join {{ ref('stg_company_gics') }} c on c.company_name_norm = k.k
group by rollup (issuer_category) order by issuer_category nulls last
