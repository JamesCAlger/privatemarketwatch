-- C4 fix round 1: fixture no_value counts per fund and field (run on a fixture ci.duckdb), and the held rows
select 'no_value' k, cik, field, count(*) n from int_text_class_read where status = 'no_value' group by all
union all select 'label_only', cik, field, count(*) from int_text_class_read where status = 'label_only' group by all
union all select 'held ' || constraint_name, cik, field, count(*) from int_text_class_held group by all
order by 1, 2, 3
