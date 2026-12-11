-- Text slice I task I5, the acceptance check: every published position with an industry_filled (int_industry_gics, all
-- quarters) maps to exactly one industry_gics rule of its fund in force at its report date, or is unmapped. Positions unmapped
-- (no rule) or several_rules (more than one; the loader refuses that case), per fund, stay at or under the fund's ceiling (var
-- industry_gics_unmapped_max, keyed by cik; a fund with no key has ceiling 0; the reason for each number is in dbt_project.yml).
-- Every such position is listed in int_industry_gics with its text. A rise is a new text with no rule (a new name in a known
-- slot): its rule is proposed in the quarter-end pass, never guessed in a build. Fails the build above the ceiling.
with ceiling as (
    select * from (values ('-', 0)
    {% for k, v in var('industry_gics_unmapped_max', {}).items() %}, ('{{ k }}', {{ v }}){% endfor %}
    ) t(cik, ceiling)
)
select g.cik, count(*) as positions, count(distinct g.industry_key) as texts
    , string_agg(distinct g.gics_status || ' ' || g.industry_filled, '; ') as listed
    , coalesce(any_value(ce.ceiling), 0) as ceiling
from {{ ref('int_industry_gics') }} g
left join ceiling ce on ce.cik = g.cik
where g.gics_status in ('unmapped', 'several_rules')
group by g.cik
having count(*) > coalesce(any_value(ce.ceiling), 0)
