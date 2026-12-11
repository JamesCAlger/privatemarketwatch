-- Slice I task I5b: positions where the text sector and the company sector differ (int_industry_gics_differ), per fund, against
-- the positions where both are present; the rows whose cache row was copied from a printed industry (extracted_industry) are
-- counted apart. Then the ten largest (industry text, text sector, company sector) pairs per fund by positions. Read only.
with present as (
    select g.cik, count(*) as both_present
    from main.int_industry_gics g
    join main.int_industry_company_gics c using (accession, context_id)
    where g.text_gics_sector is not null and c.company_gics_sector is not null
    group by 1
)
, d as (
    select cik, count(*) as differ, count(*) filter (where company_gics_source = 'extracted_industry') as differ_extracted
    from main.int_industry_gics_differ group by 1
)
, pairs as (
    select cik, industry_filled, text_gics_sector, company_gics_sector, count(*) as positions
        , count(distinct issuer) as issuers
        , string_agg(distinct company_gics_source, '|' order by company_gics_source) as sources
        , row_number() over (partition by cik order by count(*) desc, industry_filled, company_gics_sector) as rn
    from main.int_industry_gics_differ
    group by 1, 2, 3, 4
)
select 'fund' as part, b.cik, null as industry_filled, null as text_gics_sector, null as company_gics_sector
    , b.both_present as positions, d.differ as issuers_or_differ, d.differ_extracted as rn_or_extracted, null as sources
from present b left join d using (cik)
union all
select 'pair', cik, industry_filled, text_gics_sector, company_gics_sector, positions, issuers, rn, sources
from pairs where rn <= 10
order by part, cik, rn_or_extracted
