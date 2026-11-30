-- Text slice C task C3: every published instrument text (positions published after corrections, all quarters) matches exactly one
-- unconditional class_text rule in force, or conditional rules with disjoint conditions; a heading text a rule names likewise
-- (int_class_text_coverage status mapped). Texts that are unmapped or in conflict, per fund, stay at or under the fund's measured
-- ceiling (var class_text_unmapped_max, keyed by cik; a fund with no key has ceiling 0; the reason for each number is in
-- dbt_project.yml). Measured 2026-11-29 after the C3 mapping: 0 in every fund. A rise is a new spelling or a new text in a new
-- quarter (the plan's "changed" trigger): it is listed, never guessed. Fails the build above the ceiling.
with ceiling as (
    select * from (values ('-', 0)
    {% for k, v in var('class_text_unmapped_max', {}).items() %}, ('{{ k }}', {{ v }}){% endfor %}
    ) t(cik, ceiling)
)
select c.cik, count(*) as texts
    , string_agg(c.source || ': ' || c.text_key || ' (' || c.positions || ')', '; ' order by c.positions desc) as listed
    , coalesce(any_value(ce.ceiling), 0) as ceiling
from {{ ref('int_class_text_coverage') }} c
left join ceiling ce on ce.cik = c.cik
where c.status in ('unmapped', 'conflict')
group by c.cik
having count(*) > coalesce(any_value(ce.ceiling), 0)
