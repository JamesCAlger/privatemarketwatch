-- Slice I task I5b: production CORPORATE issuer names (every fund, private_markets_holdings, read only here) whose SQL key is
-- not a cache key, grouped by the shape of the miss, with examples: a cache key that equals the SQL key with white space or
-- punctuation removed (a normalisation difference would show here), a cache key that begins with the SQL key, a key over two
-- characters long, the share with a digit, and the rest. Run through dbt show (the query calls the macro):
--   .venv/Scripts/dbt.exe show --profiles-dir . --no-version-check --inline "$(cat scripts/text/q_i5b_7_production_name_misses.sql)"
with n as (
    select distinct issuer_name, cik from {{ source("pipeline", "private_markets_holdings") }}
    where issuer_name is not null and issuer_category = 'CORPORATE'
)
, k as (select n.issuer_name, min(n.cik) as cik, {{ company_name_key('n.issuer_name') }} as k from n group by n.issuer_name)
, miss as (
    select k.* from k left join {{ ref('stg_company_gics') }} c on c.company_name_norm = k.k where c.company_name_norm is null
)
, cache_squeezed as (
    select regexp_replace(company_name_norm, '[^a-z0-9]', '', 'g') as sq, min(company_name_norm) as ck
    from {{ ref('stg_company_gics') }} group by 1
)
, shaped as (
    select m.*, cs.ck as squeezed_match
        , case
            when cs.ck is not null then 'same_letters_other_punctuation'
            when length(m.k) <= 2 then 'key_two_chars_or_less'
            when regexp_matches(m.issuer_name, '^\d{5,}[.\-]') then 'opaque_numeric_id'
            else 'other'
          end as shape
    from miss m
    left join cache_squeezed cs on cs.sq = regexp_replace(m.k, '[^a-z0-9]', '', 'g')
)
select shape, count(*) as names, count(distinct cik) as funds
    , string_agg(issuer_name || ' => ' || k || coalesce(' ~ ' || squeezed_match, ''), ' || ') filter (where rn <= 6) as examples
from (select *, row_number() over (partition by shape order by hash(issuer_name)) as rn from shaped)
group by shape order by names desc
