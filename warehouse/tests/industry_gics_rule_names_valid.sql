-- Text slice I task I5: every industry_gics rule names GICS names that exist in the GICS list (seed gics_hierarchy) and sit
-- under each other: the sector is a sector, the industry group is a group whose sector is the rule's sector, and the
-- sub-industry (where given) is a sub-industry whose group is the rule's group. Ceiling 0, error on any row. The names are
-- checked as names only: whether the text means that sector is the owner's read (docs/i5_industry_gics.csv).
with grp as (
    select distinct industry_group, sector from {{ ref('gics_hierarchy') }}
)

select r.rule_id, r.cik, r.industry_printed, r.gics_sector, r.gics_industry_group, r.gics_sub_industry
    , case
        when not exists (select 1 from {{ ref('gics_hierarchy') }} h where h.sector = r.gics_sector) then 'sector_not_in_list'
        when g.industry_group is null then 'group_not_under_sector'
        when r.gics_sub_industry is not null and s.sub_industry is null then 'sub_industry_not_under_group'
      end as problem
from {{ ref('int_industry_gics_rule') }} r
left join grp g on g.industry_group = r.gics_industry_group and g.sector = r.gics_sector
left join {{ ref('gics_hierarchy') }} s on s.sub_industry = r.gics_sub_industry and s.industry_group = r.gics_industry_group
where not exists (select 1 from {{ ref('gics_hierarchy') }} h where h.sector = r.gics_sector)
   or g.industry_group is null
   or (r.gics_sub_industry is not null and s.sub_industry is null)
