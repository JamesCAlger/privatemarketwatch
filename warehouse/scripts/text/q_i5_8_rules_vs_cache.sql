-- Slice I task I5 (kept in task I5b, I5 review B4): the reviewer's independent check of the drafted rules, as a query. Every
-- industry_gics rule (int_industry_gics_rule) against production's label cache (data/output/gics_label_cache.csv, read only:
-- a diagnostic, not a dbt test) and the GICS seed (gics_hierarchy). Cache rows: the exact industry_printed, else every row
-- whose label equals it case-folded. Returns one row per rule and problem; expected 0 rows:
--   no_cache_row            the cache holds no row for the text
--   cache_not_gics          a cache row is Other, aggregate, or a name not in the seed
--   sector_or_group_differs a cache row's seed sector or industry group is not the rule's
--   sub_industry_differs    the rule's sub-industry is set and is not the cache rows' sub-industry
--   sub_industry_rule       the rule keeps a sub-industry where the text does not name it, or drops one it names (name key:
--                           lower case, '&' read as 'and', letters and digits only)
--   draft_source_differs    draft_source is not label_cache_<a cache row's source>, with _casefold exactly when case-folded
--   not_in_seed             the rule's sector and group are not a parent pair in the seed
with rule as (
    select rule_id, cik, industry_printed as text, gics_sector, gics_industry_group, gics_sub_industry, draft_source
    from int_industry_gics_rule
)
, cache as (
    select raw_label, gics_sub_industry as sub, source
    from read_csv('../data/output/gics_label_cache.csv', header = true, all_varchar = true)
)
, exact as (
    select r.rule_id, c.* from rule r join cache c on c.raw_label = r.text
)
, rows_ as (
    select rule_id, raw_label, sub, source, false as case_folded from exact
    union all
    select r.rule_id, c.raw_label, c.sub, c.source, true
    from rule r join cache c on lower(c.raw_label) = lower(r.text)
    where r.rule_id not in (select rule_id from exact)
)
, j as (
    select x.*, h.sector, h.industry_group from rows_ x left join gics_hierarchy h on h.sub_industry = x.sub
)
, problems as (
    select r.rule_id, 'no_cache_row' as problem from rule r where r.rule_id not in (select rule_id from rows_)
    union all
    select distinct j.rule_id, 'cache_not_gics' from j where j.sub = 'Other' or j.source = 'aggregate' or j.sector is null
    union all
    select distinct j.rule_id, 'sector_or_group_differs' from j join rule r using (rule_id)
    where j.sector is distinct from r.gics_sector or j.industry_group is distinct from r.gics_industry_group
    union all
    select distinct j.rule_id, 'sub_industry_differs' from j join rule r using (rule_id)
    where r.gics_sub_industry is not null and j.sub is distinct from r.gics_sub_industry
    union all
    select distinct j.rule_id, 'sub_industry_rule' from j join rule r using (rule_id)
    where (regexp_replace(lower(replace(r.text, '&', ' and ')), '[^a-z0-9]', '', 'g')
           = regexp_replace(lower(replace(j.sub, '&', ' and ')), '[^a-z0-9]', '', 'g')) <> (r.gics_sub_industry is not null)
    union all
    select r.rule_id, 'draft_source_differs' from rule r
    where not exists (select 1 from j where j.rule_id = r.rule_id
                      and r.draft_source = 'label_cache_' || j.source || case when j.case_folded then '_casefold' else '' end)
    union all
    select r.rule_id, 'not_in_seed' from rule r
    where not exists (select 1 from gics_hierarchy h where h.sector = r.gics_sector and h.industry_group = r.gics_industry_group)
)
select p.problem, r.cik, r.text, r.gics_sector, r.gics_industry_group, r.gics_sub_industry, r.draft_source
from problems p join rule r using (rule_id)
order by p.problem, r.cik, r.text
