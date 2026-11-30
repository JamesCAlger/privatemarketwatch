-- Text slice C task C4: every position published after corrections has a category (int_class_position), per fund at or under the
-- fund's measured ceiling (var class_no_category_max, keyed by cik; a fund with no key has ceiling 0; reasons in dbt_project.yml).
-- Measured 2026-11-29 after the cash rule (ruling 14): 9 in one fund (positions whose page prints no instrument text). Fix round 1 (ruling
-- 16): those 9 take the label's category (label_only), so 0 in every fund.
-- A position read by neither entry point (read_by none) counts here too. Error above the ceiling.
with ceiling as (
    select * from (values ('-', 0)
    {% for k, v in var('class_no_category_max', {}).items() %}, ('{{ k }}', {{ v }}){% endfor %}
    ) t(cik, ceiling)
)
select p.cik, count(*) as positions, coalesce(any_value(c.ceiling), 0) as ceiling
    , string_agg(p.accession || '|' || p.context_id, '; ' order by p.accession, p.context_id) as listed
from {{ ref('int_class_position') }} p
left join ceiling c on c.cik = p.cik
where p.category is null
group by p.cik
having count(*) > coalesce(any_value(c.ceiling), 0)
