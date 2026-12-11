-- Text slice I task I1, the acceptance check: every published position (int_row_corrected is_published, all quarters) matches
-- exactly one industry_heading rule of its fund in force at its report date. Positions with no rule (no_rule) or more than one
-- (several_rules) in int_industry_heading_match, per fund, stay at or under the fund's ceiling (var
-- industry_heading_unmatched_max, keyed by cik; a fund with no key has ceiling 0; the reason for each number is in
-- dbt_project.yml). Measured 2026-12-07: 0 in every fund. A rise is a quarter outside every rule's dates (a filing older than
-- the first rule) or overlapping rules: it is listed, never guessed. Fails the build above the ceiling.
with ceiling as (
    select * from (values ('-', 0)
    {% for k, v in var('industry_heading_unmatched_max', {}).items() %}, ('{{ k }}', {{ v }}){% endfor %}
    ) t(cik, ceiling)
)
select m.cik, count(*) as positions
    , string_agg(distinct m.heading_reading || ' ' || cast(m.report_date as varchar), '; ') as listed
    , coalesce(any_value(ce.ceiling), 0) as ceiling
from {{ ref('int_industry_heading_match') }} m
left join ceiling ce on ce.cik = m.cik
where m.heading_reading in ('no_rule', 'several_rules')
group by m.cik
having count(*) > coalesce(any_value(ce.ceiling), 0)
