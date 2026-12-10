-- Text slice F task F2e: footnotes that need a rule and have none in force (int_footnote_class.class_status unclassified),
-- per fund, at or under the fund's ceiling (var footnote_unclassified_max, keyed by cik; no key is ceiling 0; reasons in
-- dbt_project.yml). A rise is a wording not seen before in a new filing: it is listed here and waits for a rule, it is never
-- read by guess. Fails the build above the ceiling.
with ceiling as (
    select * from (values ('-', 0)
    {% for k, v in var('footnote_unclassified_max', {}).items() %}, ('{{ k }}', {{ v }}){% endfor %}
    ) t(cik, ceiling)
)
select c.cik, count(*) as footnotes, count(distinct c.family_key) as families, coalesce(any_value(ce.ceiling), 0) as ceiling
from {{ ref('int_footnote_class') }} c
left join ceiling ce on ce.cik = c.cik
where c.class_status = 'unclassified'
group by c.cik
having count(*) > coalesce(any_value(ce.ceiling), 0)
