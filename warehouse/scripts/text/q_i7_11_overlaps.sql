-- Slice I task I7 (fix round 1): rows of the text GICS fields whose cause is non_industry_section although a production-path cause
-- (production_label_path or production_company_path) also holds (tests_matched), per fund and field.
select cik, field
    , count(*) as non_industry_section
    , count(*) filter (where contains(',' || tests_matched || ',', ',production_label_path,')) as also_label_path
    , count(*) filter (where contains(',' || tests_matched || ',', ',production_company_path,')) as also_company_path
from main.cmp_industry
where cause = 'non_industry_section' and field in ('sector', 'industry_group', 'sub_industry')
group by 1, 2
order by 1, 2
