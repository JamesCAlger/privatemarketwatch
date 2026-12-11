-- Slice I task I7: agreement on the text GICS fields split by how the draft rule was made. A rule drafted from production's label cache on
-- the exact text (draft_source not ending _casefold) agrees with production's label path by construction; a case-folded draft rests on a
-- cache row production's label path does not look up for the printed text. Also split by production_gics_path (label, company, other).
select cik, field
    , count(*) filter (where status = 'agree') as agree
    , count(*) filter (where status = 'agree' and draft_source not like '%\_casefold' escape '\') as agree_exact_draft
    , count(*) filter (where status = 'agree' and draft_source like '%\_casefold' escape '\') as agree_casefold_draft
    , count(*) filter (where status = 'agree' and draft_source not like '%\_casefold' escape '\' and production_gics_path = 'label')
        as agree_exact_draft_label_path
    , count(*) filter (where status = 'agree' and draft_source not like '%\_casefold' escape '\' and production_gics_path = 'company')
        as agree_exact_draft_company_path
    , count(*) filter (where status = 'agree' and draft_source like '%\_casefold' escape '\' and production_gics_path = 'label')
        as agree_casefold_draft_label_path
    , count(*) filter (where status = 'agree' and draft_source like '%\_casefold' escape '\' and production_gics_path = 'company')
        as agree_casefold_draft_company_path
    , count(*) filter (where status = 'agree' and production_gics_path not in ('label', 'company')) as agree_other_path
from main.cmp_industry
where field in ('sector', 'industry_group', 'sub_industry')
group by 1, 2
order by 1, case field when 'sector' then 1 when 'industry_group' then 2 else 3 end
