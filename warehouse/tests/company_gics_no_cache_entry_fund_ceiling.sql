-- Text slice I task I5b: published positions (int_industry_company_gics, all quarters) whose issuer key production's company cache
-- does not hold (company_status no_cache_entry), per fund, stay at or under the fund's ceiling (var
-- company_gics_no_cache_entry_max, keyed by cik; a fund with no key has ceiling 0; the reason for each number is in
-- dbt_project.yml). no_cache_entry means the exact key of the warehouse's issuer is not a cache key: mostly the shape of the join
-- (the cache is keyed on production's as-filed names, which production reaches by lookups the warehouse does not reproduce), so
-- the ceiling measures the join, not new companies (scripts/text/q_i5b_15_miss_split.sql). Every such position is listed in
-- int_industry_company_gics; per fund and quarter, by class, in docs/i5b_company_gics_no_cache_entry.csv (c5_prod_unclassified
-- and c1_no_production_row are the only candidates for a new company). A rise is a new name, a new quarter production has not
-- built, or a changed issuer reading. Fails the build above the ceiling.
with ceiling as (
    select * from (values ('-', 0)
    {% for k, v in var('company_gics_no_cache_entry_max', {}).items() %}, ('{{ k }}', {{ v }}){% endfor %}
    ) t(cik, ceiling)
)
select c.cik, count(*) as positions, count(distinct c.company_name_key) as keys
    , coalesce(any_value(ce.ceiling), 0) as ceiling
from {{ ref('int_industry_company_gics') }} c
left join ceiling ce on ce.cik = c.cik
where c.company_status = 'no_cache_entry'
group by c.cik
having count(*) > coalesce(any_value(ce.ceiling), 0)
