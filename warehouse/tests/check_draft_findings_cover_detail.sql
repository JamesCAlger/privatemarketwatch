-- Slice 6 S6 (2026-12-14; spec 2.8): for every check of macro check_draft_sources, every row of int_<check>_detail is in exactly one
-- finding of int_<check>_finding_draft (same fund and keys), each finding counts exactly its detail positions (fund-level checks: the
-- sum of the detail's positions column), every detail group is a group of that check in seed check_group, and no finding id is used
-- twice. Returns one row per problem. Ceiling 0, error.
{%- set sources = check_draft_sources() %}
{% for s in sources %}
{%- set detail = ref('int_' ~ s.check ~ '_detail') %}
{%- set finding = ref('int_' ~ s.check ~ '_finding_draft') %}
{{ 'union all' if not loop.first }}
select '{{ s.check }}' as "check", 'detail row in no finding or in two' as problem, d.cik, cast(d.group_id as varchar) as group_id
from {{ detail }} d
where (select count(*) from {{ finding }} f
       where f.cik = d.cik{% for k in s['keys'] %} and f.{{ k }} is not distinct from d.{{ k }}{% endfor %}) <> 1
union all
select '{{ s.check }}', 'finding positions differ from its detail', f.cik, f.group_id
from {{ finding }} f
left join {{ detail }} d on d.cik = f.cik{% for k in s['keys'] %} and d.{{ k }} is not distinct from f.{{ k }}{% endfor %}
group by f.finding_id, f.cik, f.group_id, f.positions
{%- if s['fund_level'] %}
having coalesce(sum(d.positions), 0) <> f.positions
{%- else %}
having count(distinct d.accession || '|' || d.context_id) <> f.positions
{%- endif %}
union all
select '{{ s.check }}', 'detail group not in seed check_group for this check', d.cik, d.group_id
from {{ detail }} d
where d.group_id not in (select group_id from {{ ref('check_group') }} where check_id = '{{ s.check }}')
union all
select '{{ s.check }}', 'finding id used twice', any_value(f.cik), any_value(f.group_id)
from {{ finding }} f
group by f.finding_id
having count(*) > 1
{% endfor %}
