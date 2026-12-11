-- Slice I task I0 (g): the industry texts behind each path of q_i0_21 (same definitions, copied from it), per fund: the
-- five texts with most rows in each path other than label_reproduced, with rows, distinct sub-industries and sectors on
-- them in production.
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
, agg as (
    select cik, path, coalesce(label, '(no text)') as text, count(*) as rows_, count(distinct sub) as subs,
        count(distinct gics_sector) as sectors,
        row_number() over (partition by cik, path order by count(*) desc, coalesce(label, '(no text)')) as rk
    from c where path <> 'label_reproduced' group by 1, 2, 3
)
select cik, path, rk, text, rows_, subs, sectors from agg where rk <= 5 order by cik, path, rk
