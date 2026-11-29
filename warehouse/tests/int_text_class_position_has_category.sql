-- Text slice C task C4: every position published after corrections has a category (int_text_class_position), per fund at or under the
-- fund's measured ceiling (var class_no_category_max, keyed by cik; a fund with no key has ceiling 0; reasons in dbt_project.yml).
-- Measured 2026-11-29 after the cash rule (ruling 14): 9 in one fund, 0 in the others. The 9 are positions whose page prints no instrument
-- text (the name read took the instrument from the label); the label is a check only, never a value, so no category is read for them.
-- A position read by neither entry point (read_by none) counts here too. Error above the ceiling.
with ceiling as (
    select * from (values ('-', 0)
    {% for k, v in var('class_no_category_max', {}).items() %}, ('{{ k }}', {{ v }}){% endfor %}
    ) t(cik, ceiling)
)
select p.cik, count(*) as positions, coalesce(any_value(c.ceiling), 0) as ceiling
    , string_agg(p.accession || '|' || p.context_id, '; ' order by p.accession, p.context_id) as listed
from {{ ref('int_text_class_position') }} p
left join ceiling c on c.cik = p.cik
where p.category is null
group by p.cik
having count(*) > coalesce(any_value(c.ceiling), 0)
