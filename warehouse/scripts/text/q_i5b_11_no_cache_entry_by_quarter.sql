-- Slice I task I5b: positions with no cache entry (company_status no_cache_entry, int_industry_company_gics: the exact key of the
-- warehouse's issuer is not a cache key) per fund and quarter, with the fund's positions that quarter, the share, the distinct
-- keys, the five keys with most positions, and (fix round 1) the split into the five classes of q_i5b_15_miss_split.sql, same
-- definitions and order (first that holds): 1 no production row; 2 production's issuer key is a cache key; 3 production's
-- canonical-name key is a cache key; 4 production holds a label through a lookup the warehouse does not reproduce;
-- 5 production unclassified too. Only classes 5 and 1 are candidates for a new company: c5_prod_unclassified is the figure
-- for "new companies per fund and quarter", with c1 beside it (cannot be told). The full list is
-- docs/i5b_company_gics_no_cache_entry.csv, written by scripts/text/i5b_export_no_cache_entry.py (which compiles this file
-- with dbt: it calls a macro, refs and a source). Reads production's holdings (read only), so a script query, never a model.
with miss as (
    select accession, context_id, cik, report_date, issuer, company_name_key
    from {{ ref('int_industry_company_gics') }} where company_status = 'no_cache_entry'
)
, prod as (
    select accession_number as accession, src_context_id as context_id
        , nullif(gics_sub_industry, '') as gics_sub_industry
        , {{ company_name_key('issuer_name') }} as issuer_key
        , {{ company_name_key('canonical_name') }} as canonical_key
    from {{ source('pipeline', 'private_markets_holdings') }}
    where source = 'bdc' and cik in (select cik from {{ ref('stg_v05_scope') }})
)
, classed as (
    select m.accession, m.context_id, m.cik, m.report_date
        , case
            when count(p.accession) = 0 then 1
            when bool_or(ci.company_name_norm is not null) then 2
            when bool_or(cc.company_name_norm is not null) then 3
            when bool_or(p.gics_sub_industry is not null) then 4
            else 5
          end as class
    from miss m
    left join prod p on p.accession = m.accession and p.context_id = m.context_id
    left join {{ ref('stg_company_gics') }} ci on ci.company_name_norm = p.issuer_key
    left join {{ ref('stg_company_gics') }} cc on cc.company_name_norm = p.canonical_key
    group by m.accession, m.context_id, m.cik, m.report_date
)
, class_counts as (
    select cik, report_date
        , count(*) filter (where class = 1) as c1_no_production_row
        , count(*) filter (where class = 2) as c2_prod_issuer_key_in_cache
        , count(*) filter (where class = 3) as c3_prod_canonical_key_in_cache
        , count(*) filter (where class = 4) as c4_prod_label_other_fallback
        , count(*) filter (where class = 5) as c5_prod_unclassified
    from classed group by 1, 2
)
, k as (
    select cik, report_date, company_name_key, count(*) as n from miss group by 1, 2, 3
)
, top_keys as (
    select cik, report_date, string_agg(company_name_key || ' (' || n || ')', '; ' order by n desc, company_name_key) as top_keys
    from (select *, row_number() over (partition by cik, report_date order by n desc, company_name_key) as rn from k)
    where rn <= 5
    group by 1, 2
)
select c.cik
    , case c.cik when '0001287750' then 'Ares' when '0001803498' then 'BCRED' when '0001812554' then 'Blue Owl'
                 when '0001837532' then 'Apollo' when '0001838126' then 'HPS' else c.cik end as fund
    , c.report_date
    , count(*) as positions
    , count(*) filter (where c.company_status = 'no_cache_entry') as no_cache_entry
    , round(100.0 * count(*) filter (where c.company_status = 'no_cache_entry') / count(*), 1) as no_cache_entry_pct
    , count(distinct c.company_name_key) filter (where c.company_status = 'no_cache_entry') as keys_no_cache_entry
    , coalesce(any_value(cc.c1_no_production_row), 0) as c1_no_production_row
    , coalesce(any_value(cc.c2_prod_issuer_key_in_cache), 0) as c2_prod_issuer_key_in_cache
    , coalesce(any_value(cc.c3_prod_canonical_key_in_cache), 0) as c3_prod_canonical_key_in_cache
    , coalesce(any_value(cc.c4_prod_label_other_fallback), 0) as c4_prod_label_other_fallback
    , coalesce(any_value(cc.c5_prod_unclassified), 0) as c5_prod_unclassified
    , any_value(t.top_keys) as top_keys
from {{ ref('int_industry_company_gics') }} c
left join class_counts cc on cc.cik = c.cik and cc.report_date = c.report_date
left join top_keys t on t.cik = c.cik and t.report_date = c.report_date
group by c.cik, c.report_date
order by c.cik, c.report_date
