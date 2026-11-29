-- Text slice C task C5: freshness rows per kind and fund (all keys, all fields) at or under the measured ceiling (var class_freshness_max,
-- keyed by kind then cik; a missing key has ceiling 0; values in dbt_project.yml). Warn: a rise is a new drift between the page and
-- the label to read, listed in int_text_class_freshness; it is not a pass mark and not a verdict on which side is stale.
{{ config(severity='warn', warn_if='>0') }}
with ceiling as (
    select * from (values ('-', '-', 0)
    {% for k, funds in var('class_freshness_max', {}).items() %}{% for c, v in funds.items() %}, ('{{ k }}', '{{ c }}', {{ v }}){% endfor %}{% endfor %}
    ) t(kind, cik, ceiling)
)
select f.kind, f.cik, count(*) as freshness_rows, coalesce(any_value(c.ceiling), 0) as ceiling
from {{ ref('int_text_class_freshness') }} f
left join ceiling c on c.kind = f.kind and c.cik = f.cik
group by f.kind, f.cik
having count(*) > coalesce(any_value(c.ceiling), 0)
