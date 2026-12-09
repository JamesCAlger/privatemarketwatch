-- Slice I task I5b fix round 1: why a position is no_cache_entry (int_industry_company_gics: the exact key of the warehouse's
-- issuer, macro company_name_key, is not a cache key). Each such position is joined to production's rows of the same accession
-- and context (private_markets_holdings, bdc rows of the five funds, read only here; the models never read it) and put in the
-- FIRST class that holds, in this order (the classes are mutually exclusive):
--   1 no_production_row          production has no row for the position (mostly quarters after production's build): cannot
--                                be told apart from a new company
--   2 prod_issuer_key_in_cache   the same key expression on production's issuer_name is a cache key (any value): a true
--                                difference in the input string
--   3 prod_canonical_key_in_cache  the key of production's canonical_name is a cache key (any value)
--   4 prod_label_other_fallback  production holds a gics_sub_industry anyway: it reached a label by a lookup the warehouse does
--                                not reproduce (the name as filed, the short name before a loan word)
--   5 prod_unclassified          none of these: production has no label either; with class 1, the only candidates for a
--                                company production's classifier has not seen
-- Also per fund: positions whose warehouse issuer is the same string as production's issuer_name (on any of its rows).
-- Run through dbt show (the query calls the macro and a source):
--   .venv/Scripts/dbt.exe show --profiles-dir . --no-version-check --limit 20 --inline "$(cat scripts/text/q_i5b_15_miss_split.sql)"
with miss as (
    select accession, context_id, cik, issuer from {{ ref('int_industry_company_gics') }} where company_status = 'no_cache_entry'
)
, prod as (
    select accession_number as accession, src_context_id as context_id, issuer_name, canonical_name
        , nullif(gics_sub_industry, '') as gics_sub_industry
        , {{ company_name_key('issuer_name') }} as issuer_key
        , {{ company_name_key('canonical_name') }} as canonical_key
    from {{ source('pipeline', 'private_markets_holdings') }}
    where source = 'bdc' and cik in (select cik from {{ ref('stg_v05_scope') }})
)
, per_position as (
    select m.accession, m.context_id, m.cik
        , count(p.accession) > 0 as has_row
        , coalesce(bool_or(ci.company_name_norm is not null), false) as issuer_key_in_cache
        , coalesce(bool_or(cc.company_name_norm is not null), false) as canonical_key_in_cache
        , coalesce(bool_or(p.gics_sub_industry is not null), false) as prod_label
        , coalesce(bool_or(p.issuer_name = m.issuer), false) as same_issuer_string
    from miss m
    left join prod p on p.accession = m.accession and p.context_id = m.context_id
    left join {{ ref('stg_company_gics') }} ci on ci.company_name_norm = p.issuer_key
    left join {{ ref('stg_company_gics') }} cc on cc.company_name_norm = p.canonical_key
    group by m.accession, m.context_id, m.cik
)
, classed as (
    select *, case
            when not has_row then '1 no_production_row'
            when issuer_key_in_cache then '2 prod_issuer_key_in_cache'
            when canonical_key_in_cache then '3 prod_canonical_key_in_cache'
            when prod_label then '4 prod_label_other_fallback'
            else '5 prod_unclassified'
          end as class
    from per_position
)
select cik, count(*) as no_cache_entry
    , count(*) filter (where class = '1 no_production_row') as c1_no_production_row
    , count(*) filter (where class = '2 prod_issuer_key_in_cache') as c2_prod_issuer_key_in_cache
    , count(*) filter (where class = '3 prod_canonical_key_in_cache') as c3_prod_canonical_key_in_cache
    , count(*) filter (where class = '4 prod_label_other_fallback') as c4_prod_label_other_fallback
    , count(*) filter (where class = '5 prod_unclassified') as c5_prod_unclassified
    , count(*) filter (where same_issuer_string) as same_issuer_string
from classed
group by rollup (cik) order by cik nulls last
