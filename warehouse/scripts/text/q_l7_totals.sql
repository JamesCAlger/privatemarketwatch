-- Text slice L task L7: totals. findings, held rows, held rows by constraint, constraint rows. Read-only.
select 'findings' as what, count(*)::varchar as n from int_text_name_finding
union all select 'held rows', count(*)::varchar from int_text_name_held
union all select 'sum finding positions', sum(positions)::varchar from int_text_name_finding
union all select 'held ' || constraint_name, count(*)::varchar from int_text_name_held group by constraint_name
union all select 'constraint rows', count(*)::varchar from int_text_name_constraint
union all select 'N7 fail with fv not positive', count(*)::varchar from int_text_name_constraint where constraint_name like 'N7%' and result = 'fail' and fair_value_not_positive
union all select 'N6 fail with fv not positive', count(*)::varchar from int_text_name_constraint where constraint_name like 'N6%' and result = 'fail' and fair_value_not_positive
union all select 'N6 fail', count(*)::varchar from int_text_name_constraint where constraint_name like 'N6%' and result = 'fail';
