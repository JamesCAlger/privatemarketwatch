-- Owner rulings of 2026-11-30: the slice C counts, base snapshot (21c615b6) against the live build. Held rows and findings by constraint,
-- constraint failures by constraint, C9 candidates by rule key (position-and-key pairs), freshness rows, category and type grades
-- (int_class_position), unsure vocabulary lines and vocabulary rules.
attach '../scratch/2026-11-30_owner_rulings/base_21c615b6.duckdb' as base (read_only);
with m as (
    select 'held rows' as what, constraint_name as k, count(*) as n, 'old' as side from base.main.int_text_class_held group by all
    union all select 'held rows', constraint_name, count(*), 'new' from main.int_text_class_held group by all
    union all select 'findings', constraint_name, count(*), 'old' from base.main.int_text_class_finding group by all
    union all select 'findings', constraint_name, count(*), 'new' from main.int_text_class_finding group by all
    union all select 'constraint fail', constraint_name, count(*), 'old' from base.main.int_text_class_constraint where result = 'fail' group by all
    union all select 'constraint fail', constraint_name, count(*), 'new' from main.int_text_class_constraint where result = 'fail' group by all
    union all select 'constraint findings', 'all', count(*), 'old' from base.main.int_text_class_constraint_finding
    union all select 'constraint findings', 'all', count(*), 'new' from main.int_text_class_constraint_finding
    union all select 'c9 pairs', rule, count(distinct accession || '|' || context_id), 'old' from base.main.int_class_value_candidate group by all
    union all select 'c9 pairs', rule, count(distinct accession || '|' || context_id), 'new' from main.int_class_value_candidate group by all
    union all select 'c9 rows', 'all', count(*), 'old' from base.main.int_class_value_candidate
    union all select 'c9 rows', 'all', count(*), 'new' from main.int_class_value_candidate
    union all select 'freshness rows', 'all', count(*), 'old' from base.main.int_text_class_freshness
    union all select 'freshness rows', 'all', count(*), 'new' from main.int_text_class_freshness
    union all select 'category grade', coalesce(category_grade, '(none)'), count(*), 'old' from base.main.int_class_position group by all
    union all select 'category grade', coalesce(category_grade, '(none)'), count(*), 'new' from main.int_class_position group by all
    union all select 'category status', coalesce(category_status, '(none)'), count(*), 'old' from base.main.int_class_position group by all
    union all select 'category status', coalesce(category_status, '(none)'), count(*), 'new' from main.int_class_position group by all
    union all select 'category', coalesce(category, '(none)'), count(*), 'old' from base.main.int_class_position group by all
    union all select 'category', coalesce(category, '(none)'), count(*), 'new' from main.int_class_position group by all
    union all select 'type', coalesce(instrument_type, '(none)'), count(*), 'old' from base.main.int_class_position group by all
    union all select 'type', coalesce(instrument_type, '(none)'), count(*), 'new' from main.int_class_position group by all
    union all select 'rollup_status', coalesce(rollup_status, '(none)'), count(*), 'old' from base.main.int_class_position group by all
    union all select 'rollup_status', coalesce(rollup_status, '(none)'), count(*), 'new' from main.int_class_position group by all
    union all select 'vocabulary rules', 'all', count(*), 'old' from base.main.int_class_text_rule
    union all select 'vocabulary rules', 'all', count(*), 'new' from main.int_class_text_rule
    union all select 'unsure lines', 'all', count(*) filter (where unsure_other is not null), 'old' from base.main.int_class_text_rule
    union all select 'unsure lines', 'all', count(*) filter (where unsure_other is not null), 'new' from main.int_class_text_rule
)
select what, k, sum(n) filter (where side = 'old') as old, sum(n) filter (where side = 'new') as new
from m group by all
having coalesce(sum(n) filter (where side = 'old'), -1) <> coalesce(sum(n) filter (where side = 'new'), -1) or what in ('held rows', 'findings', 'c9 rows', 'freshness rows', 'constraint findings', 'vocabulary rules', 'unsure lines')
order by what, k
