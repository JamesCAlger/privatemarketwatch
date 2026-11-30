-- Owner rulings of 2026-11-30: totals on the final full build (cmp_class non-equal rows, constraint failures, held rows, findings,
-- freshness, candidate rows, fund_interest positions, category checked).
select 'cmp_class non-equal rows' as what, count(*) filter (where result not in ('equal', 'both_empty', 'not_in_production')) as n from cmp_class
union all select 'constraint failures', count(*) from int_text_class_constraint where result = 'fail'
union all select 'held rows', count(*) from int_text_class_held
union all select 'findings', count(*) from int_text_class_finding
union all select 'freshness rows', count(*) from int_text_class_freshness
union all select 'c9 candidate rows', count(*) from int_class_value_candidate
union all select 'fund_interest positions', count(*) from int_class_position where category = 'fund_interest'
union all select 'category checked', count(*) from int_class_position where category_grade = 'checked'
union all select 'fund_vehicle_step positions', count(*) from int_class_position where category_fund_vehicle_step_from is not null
