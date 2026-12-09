-- Text slice I task I2, the acceptance check: published positions (int_industry_read, all quarters) with no industry_text
-- (nothing that is an industry printed above the row at the rule's level, nor a label part), per fund, at or
-- under the fund's ceiling (var industry_text_missing_max, keyed by cik; a fund with no key has ceiling 0; the reason for each
-- number is in dbt_project.yml). Every such position is listed in int_industry_read with its status and fill_empty_reason.
-- A rise is a new non-industry section, a new quarter or a heading the read lost: listed, never guessed. Fails the build above
-- the ceiling.
with ceiling as (
    select * from (values ('-', 0)
    {% for k, v in var('industry_text_missing_max', {}).items() %}, ('{{ k }}', {{ v }}){% endfor %}
    ) t(cik, ceiling)
)
select r.cik, count(*) as positions
    , string_agg(distinct r.status || coalesce(' ' || r.fill_empty_reason, ''), '; ') as listed
    , coalesce(any_value(ce.ceiling), 0) as ceiling
from {{ ref('int_industry_read') }} r
left join ceiling ce on ce.cik = r.cik
where r.industry_text is null
group by r.cik
having count(*) > coalesce(any_value(ce.ceiling), 0)
