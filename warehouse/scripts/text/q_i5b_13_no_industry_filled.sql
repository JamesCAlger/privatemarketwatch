-- Slice I task I5b: the positions with no industry_filled (int_industry_read; ceiling industry_filled_missing_max: BCRED 71,
-- Blue Owl 48, Apollo 20, HPS 281) by company_status: how many get a company sector from production's company cache, and from
-- which source, split by the reason the industry is missing (not_industry_kind of the section, else no heading). Read only.
select r.cik, coalesce(r.not_industry_kind, '(no heading)') as section
    , count(*) as positions
    , count(*) filter (where c.company_status = 'hit') as company_sector
    , count(*) filter (where c.company_status = 'not_gics') as not_gics
    , count(*) filter (where c.company_status = 'no_cache_entry') as no_cache_entry
    , string_agg(distinct c.company_gics_source, '|' order by c.company_gics_source) filter (where c.company_status = 'hit')
        as hit_sources
    , string_agg(distinct c.company_gics_sector, '|' order by c.company_gics_sector) as sectors
from main.int_industry_read r
join main.int_industry_company_gics c using (accession, context_id)
where r.industry_filled is null
group by rollup (r.cik, coalesce(r.not_industry_kind, '(no heading)'))
order by r.cik nulls last, section nulls first
