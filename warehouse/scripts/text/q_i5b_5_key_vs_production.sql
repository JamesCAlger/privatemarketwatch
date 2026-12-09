-- Slice I task I5b: how closely macro company_name_key reproduces production's key, measured on production's own rows. For each
-- distinct production issuer_name of the five funds (stg_holdings, read only here; the models never read it), the SQL key is
-- looked up in the cache (stg_company_gics, 'Other' left out as production's lookup leaves it out) and the result set beside
-- production's gics_sub_industry for that name. Production looks the issuer name up first (pipeline/gics_classification.py
-- _apply_gics_to_holdings, pass 1), so where the SQL key hits, production's label should be the cache's:
--   sql_hit_same           SQL key hits, production holds the same sub-industry (agreement)
--   sql_hit_differs        SQL key hits, production holds another or none (a different key in Python, or the cache changed
--                          after the holdings were built)
--   sql_miss_prod_label    SQL key misses, production holds a label (production's fallbacks: short name, name as filed,
--                          canonical name; or a different key in Python)
--   sql_miss_prod_none     neither
-- Counted over distinct (issuer_name, production label) pairs and over rows. Agreement is consistency with production's
-- output, not proof that the Python key is the same string. The SQL key is compiled in by dbt: run through dbt show, or
-- the compiled file target/compiled/... ; the query below calls the macro, so run it with:
--   .venv/Scripts/dbt.exe show --profiles-dir . --no-version-check --inline "$(cat scripts/text/q_i5b_5_key_vs_production.sql)"
with h as (
    select issuer_name, gics_sub_industry as prod_sub, count(*) as rows_
    from {{ ref('stg_holdings') }} group by 1, 2
)
, k as (
    select h.*, {{ company_name_key('h.issuer_name') }} as k from h
)
, j as (
    select k.*, c.gics_sub_industry as cache_sub
    from k left join {{ ref('stg_company_gics') }} c on c.company_name_norm = k.k and c.gics_sub_industry <> 'Other'
)
select case
        when cache_sub is not null and cache_sub = prod_sub then 'sql_hit_same'
        when cache_sub is not null then 'sql_hit_differs'
        when prod_sub is not null then 'sql_miss_prod_label'
        else 'sql_miss_prod_none'
      end as outcome
    , count(*) as names, sum(rows_) as rows_
from j group by 1 order by 1
