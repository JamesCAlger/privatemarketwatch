-- Slice I task I5b: per fund, positions with a cache row (company_status hit or not_gics, int_industry_company_gics) by the cache
-- row's source: how much of the company path is production's LLM reading a name alone (llm), web search, keyword rules, review
-- passes, or a copy of a fund's printed industry (extracted_industry: not independent of the text path). Read only.
select cik, company_gics_source as source
    , count(*) filter (where company_status = 'hit') as hit
    , count(*) filter (where company_status = 'not_gics') as not_gics
    , round(100.0 * count(*) filter (where company_status = 'hit')
            / sum(count(*) filter (where company_status = 'hit')) over (partition by cik), 1) as pct_of_fund_hits
from main.int_industry_company_gics
where company_status in ('hit', 'not_gics')
group by cik, company_gics_source
order by cik, hit desc
