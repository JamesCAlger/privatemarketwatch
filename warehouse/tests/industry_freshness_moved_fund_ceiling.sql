-- Text slice I task I4: issuer_moved rows of int_industry_freshness per fund (all quarters) at or under the measured ceiling (var
-- industry_freshness_moved_max, keyed by cik; a fund with no key has ceiling 0; values and dates in dbt_project.yml). Warn: a rise
-- is a new issuer that sits under another industry than in the fund's previous quarter, listed for reading. It is not a pass mark
-- and not a verdict on which quarter is right. Renames (fund_rename) and splits are not counted here.
{{ config(severity='warn', warn_if='>0') }}
with ceiling as (
    select * from (values ('-', 0)
    {% for k, v in var('industry_freshness_moved_max', {}).items() %}, ('{{ k }}', {{ v }}){% endfor %}
    ) t(cik, ceiling)
)
select f.cik, count(*) as issuer_moved_rows, coalesce(any_value(ce.ceiling), 0) as ceiling
from {{ ref('int_industry_freshness') }} f
left join ceiling ce on ce.cik = f.cik
where f.change_kind = 'issuer_moved'
group by f.cik
having count(*) > coalesce(any_value(ce.ceiling), 0)
