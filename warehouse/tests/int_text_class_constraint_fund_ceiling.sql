-- Text slice C task C8: failed class constraints (read side, all quarters) per constraint and fund at or under the measured ceiling (var
-- class_constraint_fail_max, keyed by constraint then cik; a missing key has ceiling 0; values and reasons in dbt_project.yml). Warn, not
-- error: a flag is listed for the owner (docs/c8_class_constraint_failures.csv), it is not a pass mark and it blocks nothing. A rise means
-- a new quarter, a new class reading or a new number on a row.
{{ config(severity='warn', warn_if='>0') }}
with ceiling as (
    select * from (values ('-', '-', 0)
    {% for con, funds in var('class_constraint_fail_max', {}).items() %}{% for k, v in funds.items() %}, ('{{ con }}', '{{ k }}', {{ v }}){% endfor %}{% endfor %}
    ) t(constraint_name, cik, ceiling)
)
select k.constraint_name, k.cik, count(*) as failed, coalesce(any_value(c.ceiling), 0) as ceiling
from {{ ref('int_text_class_constraint') }} k
left join ceiling c on c.constraint_name = k.constraint_name and c.cik = k.cik
where k.result = 'fail'
group by k.constraint_name, k.cik
having count(*) > coalesce(any_value(c.ceiling), 0)
