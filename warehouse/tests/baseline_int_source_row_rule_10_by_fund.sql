-- Totals slice T2 (T1 review minor 2) baseline: contexts made aggregate by rule 10 per fund, against the counts measured
-- in T1 (var rule_10_contexts, keyed by cik; values in dbt_project.yml; scripts/totals/q_t1_2_role_counts.sql and
-- q_t2_1_axis_prefix.sql). Warn when a fund's count differs from its number in EITHER direction, so that a seed edit
-- (seeds/aggregate_axis.csv) or a parser change cannot move contexts silently. A new quarter moves it too: then the
-- number is updated with the measurement.
{{ config(severity='warn', warn_if='>0') }}
with expected as (
    select * from (values ('-', 0)
    {% for k, v in var('rule_10_contexts', {}).items() %}, ('{{ k }}', {{ v }}){% endfor %}
    ) t(cik, contexts)
    where cik <> '-'
)
, found as (
    select cik, count(*) as contexts from {{ ref('int_source_row') }} where role_rule = 10 group by cik
)
select coalesce(f.cik, e.cik) as cik, coalesce(f.contexts, 0) as found, coalesce(e.contexts, 0) as expected
from found f
full join expected e on e.cik = f.cik
where coalesce(f.contexts, 0) <> coalesce(e.contexts, 0)
