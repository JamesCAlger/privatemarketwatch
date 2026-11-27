-- Text slice L task L3: published unparsed labels per fund stay at or under the fund's measured ceiling (var
-- label_unparsed_max, keyed by cik; the reason for each number is in dbt_project.yml). A fund with no entry has ceiling 0.
-- Ceiling: the var.
with ceiling as (
    select * from (values
    {% for k, v in var('label_unparsed_max').items() %}('{{ k }}', {{ v }}){% if not loop.last %}, {% endif %}{% endfor %}
    ) t(cik, ceiling)
)
select o.cik, count(*) as unparsed, coalesce(any_value(c.ceiling), 0) as ceiling
from {{ ref('int_label_outcome') }} o
left join ceiling c on c.cik = o.cik
where o.outcome = 'unparsed' and o.is_published
group by o.cik
having count(*) > coalesce(any_value(c.ceiling), 0)
