-- Text slice F task F4: filings where the footnote statuses do not tie to the share the fund itself states, on the fund's
-- own denominator (int_position_status_check.check_status not_tied), per fund and measure, at or under the ceiling (var
-- status_check_not_tied_max, keyed by cik then measure; no key is ceiling 0; reasons in dbt_project.yml). A new filing that
-- does not tie means a status was missed or wrongly given, or the fund changed its sentence: looked at, never widened.
with ceiling as (
    select * from (values ('-', '-', 0)
    {% for cik, measures in var('status_check_not_tied_max', {}).items() %}{% for measure, v in measures.items() %}
    , ('{{ cik }}', '{{ measure }}', {{ v }}){% endfor %}{% endfor %}
    ) t(cik, measure, ceiling)
)
select c.cik, c.measure, count(*) as filings
    , string_agg(cast(c.report_date as varchar) || ' ' || c.difference_pp, '; ' order by c.report_date) as listed
    , coalesce(any_value(ce.ceiling), 0) as ceiling
from {{ ref('int_position_status_check') }} c
left join ceiling ce on ce.cik = c.cik and ce.measure = c.measure
where c.check_status = 'not_tied'
group by c.cik, c.measure
having count(*) > coalesce(any_value(ce.ceiling), 0)
