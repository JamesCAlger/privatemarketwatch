-- Slice I task I5, the owner sheet (CSV docs/i5_industry_gics.csv, written by scripts/text/i5_export_sheet.py): per fund and
-- distinct industry_filled of int_industry_gics (published positions, all quarters), the positions and quarters, the drafted
-- rule's sector, industry group, sub-industry and draft_source (empty where unmapped), and production's sectors on those
-- positions with counts (stg_holdings.gics_sector joined on accession and context, accounting_record_class not
-- 'underlying_schedule', one value per position: the commonest; '(none)' where production has a row and no sector, '(no row)'
-- where it has no row). Reads production (stg_holdings, data/output/gics_label_cache.csv): a script query, never a model.
-- owner_question, computed, never a decision ('; ' between two):
--   production_several_sectors        production's positions under the text carry more than one sector (it follows the company)
--   draft_from_llm_or_fuzzy_casefold  draft_source label_cache_llm_casefold or label_cache_fuzzy_casefold: production's own
--                                     label path never applies such a row to a printed heading (it looks the exact text up)
--   production_has_no_sector          no position under the text has a production sector (production_majority_sector empty)
--   sub_industry_narrows              the rule carries a sub-industry whose GICS industry has more than one sub-industry in
--                                     the seed (gics_hierarchy), so the rule picks one of several
--   (I5 review B1, task I5b)
--   differs_from_production_majority  the drafted sector is not production's commonest sector on the text's positions
--   unmapped: <why>                   no rule: not_in_cache (the cache has no row for the text, case-folded), cache_other (a
--                                     row says Other or aggregate), gate_failed (the cache's GICS name contradicts the text's
--                                     own words, or its rows disagree); the cache's sub-industries follow in brackets
--   (slice I final fix wave, 2026-12-08)
--   text_is_a_gics_name_unmapped      unmapped, and the text's key equals the key of a GICS sector, industry group, industry or
--                                     sub-industry name in the seed gics_hierarchy (key: lower case, letters and digits, the letters
--                                     "and" removed, as macro industry_heading_name_key; "&" and "and" agree). A question, not a rule:
--                                     no mapping is written for these; the owner decides. "Paper & Forest Products" does not qualify:
--                                     the seed has no such name.
-- Read only.
with g as (
    select accession, context_id, cik, report_date, industry_filled, gics_status, rule_id, text_gics_sector
        , text_gics_industry_group, text_gics_sub_industry, draft_source
    from int_industry_gics
    where industry_filled is not null
)

, prod as (
    select accession_number as accession, src_context_id as context_id, mode(gics_sector) as sector
    from stg_holdings
    where accounting_record_class is distinct from 'underlying_schedule'
    group by 1, 2
)

, gp as (
    select g.*, case when p.accession is null then '(no row)' else coalesce(p.sector, '(none)') end as prod_sector
        , p.sector as prod_sector_value
    from g
    left join prod p on p.accession = g.accession and p.context_id = g.context_id
)

, per_text as (
    select cik, industry_filled
        , count(*) as positions, count(distinct report_date) as quarters
        , min(report_date) as first_quarter, max(report_date) as last_quarter
        , any_value(text_gics_sector) as proposed_sector
        , any_value(text_gics_industry_group) as proposed_industry_group
        , any_value(text_gics_sub_industry) as proposed_sub_industry
        , any_value(draft_source) as draft_source
        , string_agg(distinct rule_id, '|' order by rule_id) as rule_ids
        , bool_and(gics_status = 'mapped') as all_mapped
        , bool_or(gics_status = 'mapped') as any_mapped
        , count(distinct prod_sector_value) as production_sectors
    from gp
    group by cik, industry_filled
)

, sector_counts as (
    select cik, industry_filled, prod_sector, count(*) as n
        , row_number() over (partition by cik, industry_filled
                             order by (prod_sector like '(%') , count(*) desc, prod_sector) as rk
    from gp
    group by cik, industry_filled, prod_sector
)

, split as (
    select cik, industry_filled
        , string_agg(prod_sector || ': ' || n, '; ' order by n desc, prod_sector) as production_sector_split
        , max(case when rk = 1 and prod_sector not like '(%' then prod_sector end) as production_majority_sector
    from sector_counts
    group by cik, industry_filled
)

, cache as (
    select raw_label, gics_sub_industry as sub, source
    from read_csv('../data/output/gics_label_cache.csv', all_varchar = true)
)

, unmapped_why as (
    select t.cik, t.industry_filled
        , case
            when count(c.raw_label) = 0 then 'not_in_cache'
            when bool_or(c.sub = 'Other' or c.source = 'aggregate') then 'cache_other'
            else 'gate_failed'
          end as why
        , string_agg(distinct c.sub, ', ' order by c.sub) as cache_subs
    from per_text t
    left join cache c on lower(c.raw_label) = lower(t.industry_filled)
    where not t.any_mapped
    group by t.cik, t.industry_filled
)

, gics_name as (
    select distinct regexp_replace(lower(name), '[^a-z0-9]|and', '', 'g') as name_key
    from (select sector as name from gics_hierarchy union select industry_group from gics_hierarchy
          union select industry from gics_hierarchy union select sub_industry from gics_hierarchy)
)

, narrows as (
    select h.sub_industry, count(*) over (partition by h.industry) as subs_in_industry
    from gics_hierarchy h
)

select t.cik
    , case t.cik when '0001287750' then 'Ares' when '0001803498' then 'BCRED' when '0001812554' then 'Blue Owl'
                 when '0001837532' then 'Apollo' when '0001838126' then 'HPS' else t.cik end as fund
    , t.industry_filled as industry_text
    , t.positions, t.quarters, t.first_quarter, t.last_quarter
    , case when t.all_mapped then 'mapped' when t.any_mapped then 'partly_mapped' else 'unmapped' end as gics_status
    , t.proposed_sector, t.proposed_industry_group, t.proposed_sub_industry, t.draft_source, t.rule_ids
    , t.production_sectors, s.production_sector_split, s.production_majority_sector
    , nullif(concat_ws('; '
        , case when t.production_sectors > 1 then 'production_several_sectors' end
        , case when t.draft_source in ('label_cache_llm_casefold', 'label_cache_fuzzy_casefold')
               then 'draft_from_llm_or_fuzzy_casefold' end
        , case when s.production_majority_sector is null then 'production_has_no_sector' end
        , case when n.subs_in_industry > 1 then 'sub_industry_narrows' end
        , case when t.any_mapped and s.production_majority_sector is not null
                and s.production_majority_sector <> t.proposed_sector then 'differs_from_production_majority' end
        , case when not t.any_mapped then 'unmapped: ' || u.why || coalesce(' (' || u.cache_subs || ')', '') end
        , case when not t.any_mapped and exists (select 1 from gics_name gn
               where gn.name_key = regexp_replace(lower(t.industry_filled), '[^a-z0-9]|and', '', 'g'))
               then 'text_is_a_gics_name_unmapped' end
        ), '') as owner_question
from per_text t
left join split s on s.cik = t.cik and s.industry_filled = t.industry_filled
left join unmapped_why u on u.cik = t.cik and u.industry_filled = t.industry_filled
left join narrows n on n.sub_industry = t.proposed_sub_industry
order by t.cik, t.positions desc, t.industry_filled
