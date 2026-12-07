-- Slice I task I5b: positions where both sectors are present, per fund, agreeing and differing, split by whether the cache row
-- was copied from a printed industry (company_gics_source extracted_industry: agreement there is not evidence). Read only.
select g.cik
    , c.company_gics_source = 'extracted_industry' as copied_from_printed_industry
    , count(*) as both_present
    , count(*) filter (where g.text_gics_sector = c.company_gics_sector) as agree
    , count(*) filter (where g.text_gics_sector <> c.company_gics_sector) as differ
    , round(100.0 * count(*) filter (where g.text_gics_sector = c.company_gics_sector) / count(*), 1) as agree_pct
from main.int_industry_gics g
join main.int_industry_company_gics c using (accession, context_id)
where g.text_gics_sector is not null and c.company_gics_sector is not null
group by rollup (g.cik, c.company_gics_source = 'extracted_industry')
order by g.cik nulls last, 2 nulls first
