-- Slice I task I0 (g): which of production's two GICS paths set each production row's sub-industry (and so its sector), as
-- far as the files show. Production rows: stg_holdings, accounting_record_class not 'underlying_schedule' (as q_i0_2).
-- Production (pipeline/unified_holdings.py) first sets gics_sub_industry from the company path (company_gics_cache.csv by
-- the normalised issuer name, then a short name cut before a loan word; also the filed name and canonical_name, which
-- stg_holdings does not carry), then replaces it by the label path wherever the printed industry (extracted_industry) maps
-- (alias table, exact GICS name, gics_label_cache.csv), then for HPS carries a later GICS heading back to rows dated
-- through 2025-09-30 (source_encodings.gics_industry_carry_back). Two candidates are rebuilt from the files on disk (read
-- only; the caches may have changed since the production build):
--   label_sub   the GICS sub-industry whose name equals the industry text ('&' read as 'and', case folded), else
--               gics_label_cache.csv for the exact text (not 'Other', not 'aggregate'). The alias table is Python code
--               and is not read.
--   company_sub company_gics_cache.csv (not 'Other') for the issuer name normalised as gics_classification
--               _normalize_company_name (legal suffixes stripped up to three times), else for the short name.
-- path, first that applies:
--   label_reproduced   sub equals label_sub.
--   label_inferred     every row of the fund with this industry text carries one sub-industry, across two or more issuers:
--                      the label path sets one value per text, the company path one per company (the alias table, not read).
--   company_reproduced sub equals company_sub.
--   company_inferred   no industry text, or the text carries more than one sub-industry in the fund: no single label
--                      mapping set these rows; the company key was not reproduced (filed or canonical name) or, for HPS
--                      rows through 2025-09-30, the carry-back may have set it.
--   cannot_tell        a text with one issuer and one sub-industry, neither candidate equal.
--   no_sub_industry    production has none.
-- sector_matches_sub: gics_sector equals the sector of gics_sub_industry in data/reference/gics_hierarchy.json.
with p as (
    select cik, report_date, issuer_name, trim(extracted_industry) as label, gics_sector, gics_sub_industry as sub
    from stg_holdings where accounting_record_class is distinct from 'underlying_schedule'
)
, hj as (select json from read_json_objects('../data/reference/gics_hierarchy.json'))
, hk as (select unnest(json_keys(json)) as sub, json from hj)
, hier as (select sub, json_extract_string(json, '$."' || sub || '".sector') as sector from hk)
, lcache as (
    select raw_label, any_value(gics_sub_industry) as sub
    from read_csv('../data/output/gics_label_cache.csv', all_varchar = true)
    where gics_sub_industry <> 'Other' and source <> 'aggregate' group by 1
)
, ccache as (
    select company_name_norm as k, arg_max(gics_sub_industry, timestamp) as sub
    from read_csv('../data/output/company_gics_cache.csv', all_varchar = true)
    where gics_sub_industry <> 'Other' group by 1
)
, names as (
    select distinct issuer_name from p where issuer_name is not null
)
, nk as (
    select issuer_name,
        rtrim(regexp_replace(
            regexp_replace(regexp_replace(regexp_replace(lower(trim(issuer_name)),
                ',?\s*\b(llc|l\.l\.c\.|inc\.?|incorporated|corp\.?|corporation|ltd\.?|limited|l\.p\.?|lp|co\.?|company|holdings|holding|group|enterprises?|plc|p\.l\.c\.|n\.v\.|s\.a\.|ag|gmbh|international|intl\.?)\b\.?\s*$', ''),
                ',?\s*\b(llc|l\.l\.c\.|inc\.?|incorporated|corp\.?|corporation|ltd\.?|limited|l\.p\.?|lp|co\.?|company|holdings|holding|group|enterprises?|plc|p\.l\.c\.|n\.v\.|s\.a\.|ag|gmbh|international|intl\.?)\b\.?\s*$', ''),
                ',?\s*\b(llc|l\.l\.c\.|inc\.?|incorporated|corp\.?|corporation|ltd\.?|limited|l\.p\.?|lp|co\.?|company|holdings|holding|group|enterprises?|plc|p\.l\.c\.|n\.v\.|s\.a\.|ag|gmbh|international|intl\.?)\b\.?\s*$', ''),
            '\s+', ' ', 'g'), '.,;:-') as k_full,
        nullif(regexp_extract(lower(issuer_name), '^(.*?),\s*(first lien|second lien|third lien|senior secured|senior unsecured|senior subordinated|subordinated|unitranche|mezzanine|term loan|revolver|delayed draw|one stop|common equity|preferred (stock|equity|shares)|member interest|affiliated issuer|series [a-z]|class [a-z])\b', 1), '') as short_raw
    from names
)
, nk2 as (
    select nk.issuer_name, nk.k_full,
        rtrim(regexp_replace(regexp_replace(trim(nk.short_raw),
            ',?\s*\b(llc|l\.l\.c\.|inc\.?|incorporated|corp\.?|corporation|ltd\.?|limited|l\.p\.?|lp|co\.?|company|holdings|holding|group|enterprises?|plc|p\.l\.c\.|n\.v\.|s\.a\.|ag|gmbh|international|intl\.?)\b\.?\s*$', ''),
            '\s+', ' ', 'g'), '.,;:-') as k_short
    from nk
)
, comp as (
    select n.issuer_name, coalesce(c1.sub, c2.sub) as company_sub
    from nk2 n left join ccache c1 on c1.k = n.k_full left join ccache c2 on c2.k = n.k_short
)
, j as (
    select p.*, coalesce(hx.sub, lc.sub) as label_sub, c.company_sub, h.sector as sub_sector
    from p
    left join hier hx on p.label is not null and lower(replace(hx.sub, '&', 'and')) = lower(replace(p.label, '&', 'and'))
    left join lcache lc on lc.raw_label = p.label
    left join comp c on c.issuer_name = p.issuer_name
    left join hier h on h.sub = p.sub
)
, per_text as (
    select cik, label, count(distinct sub) as n_sub, count(distinct issuer_name) as n_issuer
    from j where label is not null and sub is not null group by 1, 2
)
, c as (
    select j.*, t.n_sub, t.n_issuer,
        case when j.sub is null then 'no_sub_industry'
             when j.sub = j.label_sub then 'label_reproduced'
             when t.n_sub = 1 and t.n_issuer >= 2 then 'label_inferred'
             when j.sub = j.company_sub then 'company_reproduced'
             when j.label is null or t.n_sub > 1 then 'company_inferred'
             else 'cannot_tell' end as path
    from j left join per_text t on t.cik = j.cik and t.label = j.label
)
select cik, count(*) as rows_, count(sub) as with_sub,
    count(*) filter (where path = 'label_reproduced') as label_reproduced,
    count(*) filter (where path = 'label_inferred') as label_inferred,
    count(*) filter (where path = 'company_reproduced') as company_reproduced,
    count(*) filter (where path = 'company_inferred') as company_inferred,
    count(*) filter (where path = 'company_inferred' and label is null) as company_inferred_no_text,
    count(*) filter (where path = 'cannot_tell') as cannot_tell,
    count(*) filter (where path = 'no_sub_industry') as no_sub_industry,
    count(*) filter (where path in ('label_reproduced', 'label_inferred') and company_sub = sub) as label_company_agree,
    count(*) filter (where path like 'company%' and report_date <= date '2025-09-30' and cik = '0001838126') as hps_company_through_2025_09_30,
    count(*) filter (where sub is not null and gics_sector = sub_sector) as sector_matches_sub,
    count(*) filter (where sub is not null and gics_sector is distinct from sub_sector) as sector_not_sub_sector,
    count(*) filter (where sub is null and gics_sector is not null) as sector_without_sub
from c group by 1 order by 1
