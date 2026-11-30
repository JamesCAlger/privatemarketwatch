-- Text slice C task C9: candidate positions (all quarters) per rule key and fund at or under the measured ceiling (var
-- class_value_candidate_max, keyed by rule key then cik; a missing key has ceiling 0; values in dbt_project.yml, measured by
-- scripts/text/q_c9_3_counts.sql). Warn, not error: a candidate is a change listed for the owner (docs/c9_*.csv), nothing is applied. A
-- rise means a new quarter, a new class reading or a new number on a row, and the owner's list is out of date.
{{ config(severity='warn', warn_if='>0') }}
with ceiling as (
    select * from (values ('-', '-', 0)
    {% for rule, funds in var('class_value_candidate_max', {}).items() %}{% for k, v in funds.items() %}, ('{{ rule }}', '{{ k }}', {{ v }}){% endfor %}{% endfor %}
    ) t(rule, cik, ceiling)
)
select k.rule, k.cik, count(distinct k.accession || '|' || k.context_id) as positions, coalesce(any_value(c.ceiling), 0) as ceiling
from {{ ref('int_class_value_candidate') }} k
left join ceiling c on c.rule = k.rule and c.cik = k.cik
group by k.rule, k.cik
having count(distinct k.accession || '|' || k.context_id) > coalesce(any_value(c.ceiling), 0)
