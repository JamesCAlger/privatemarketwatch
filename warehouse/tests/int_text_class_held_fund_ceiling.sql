-- Text slice C task C4: held class values per constraint and fund (int_text_class_held, read side, all quarters) at or under the measured
-- ceiling (var class_held_max, keyed by constraint then cik; a missing key has ceiling 0; values and reasons in dbt_project.yml). Warn,
-- not error: every held row is a finding listed for the owner (no pass mark); a rise is a new disagreement between texts the same filer
-- typed, or a new quarter. Covers cell_differs_from_heading, heading_conflict, label_differs, lien_without_debt and cash_text_differs
-- (measured 0 in every fund, so any is above its ceiling).
{{ config(severity='warn', warn_if='>0') }}
with ceiling as (
    select * from (values ('-', '-', 0)
    {% for con, funds in var('class_held_max', {}).items() %}{% for k, v in funds.items() %}, ('{{ con }}', '{{ k }}', {{ v }}){% endfor %}{% endfor %}
    ) t(constraint_name, cik, ceiling)
)
select h.constraint_name, h.cik, count(*) as held_rows, coalesce(any_value(c.ceiling), 0) as ceiling
from {{ ref('int_text_class_held') }} h
left join ceiling c on c.constraint_name = h.constraint_name and c.cik = h.cik
group by h.constraint_name, h.cik
having count(*) > coalesce(any_value(c.ceiling), 0)
