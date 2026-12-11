-- Text slice F task F5: positions on which the warehouse and production differ on non-accrual, per fund and cause, at or
-- under the ceiling (var cmp_nonaccrual_max, keyed by cik then cause; no key is ceiling 0; reasons in dbt_project.yml).
-- A production_only position (production says non-accrual, the warehouse does not) is tag_without_marker where the filer's
-- tag is its only route (not given, owner ruling 2026-12-11), else not_yet_explained: the warehouse lost a status production
-- has. Fails the build above the ceiling.
with ceiling as (
    select * from (values ('-', '-', 0)
    {% for cik, causes in var('cmp_nonaccrual_max', {}).items() %}{% for cause, v in causes.items() %}
    , ('{{ cik }}', '{{ cause }}', {{ v }}){% endfor %}{% endfor %}
    ) t(cik, cause, ceiling)
)
select c.cik, c.cause, count(*) as positions, coalesce(any_value(ce.ceiling), 0) as ceiling
from {{ ref('cmp_nonaccrual') }} c
left join ceiling ce on ce.cik = c.cik and ce.cause = c.cause
where c.cause is not null
group by c.cik, c.cause
having count(*) > coalesce(any_value(ce.ceiling), 0)
