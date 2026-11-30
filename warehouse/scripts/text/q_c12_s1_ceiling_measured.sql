-- C12 sweep: the measured count behind each warn ceiling of slice C (the same counting as each test, without the ceiling), so each var
-- can be compared with the count it should equal. Tests: int_text_class_held_fund_ceiling (class_held_max),
-- int_text_class_no_value_fund_ceiling (class_no_value_max), int_text_class_constraint_fund_ceiling (class_constraint_fail_max),
-- int_class_value_candidate_fund_ceiling (class_value_candidate_max), int_text_class_freshness_fund_ceiling (class_freshness_max),
-- int_text_class_rollup_incomplete_fund_ceiling (class_rollup_incomplete_max).
select 'class_held_max' as var, constraint_name as k, cik, count(*) as measured from int_text_class_held group by 2, 3
union all
select 'class_no_value_max', field, cik, count(*) from int_text_class_read
where is_published and status = 'no_value' and field in ('category', 'lien', 'instrument_type') group by 2, 3
union all
select 'class_constraint_fail_max', constraint_name, cik, count(*) from int_text_class_constraint where result = 'fail' group by 2, 3
union all
select 'class_value_candidate_max', rule, cik, count(distinct accession || '|' || context_id) from int_class_value_candidate group by 2, 3
union all
select 'class_freshness_max', kind, cik, count(*) from int_text_class_freshness group by 2, 3
union all
select 'class_rollup_incomplete_max', 'incomplete', cik, count(*) from int_class_position where rollup_status = 'incomplete' group by 2, 3
order by 1, 2, 3
