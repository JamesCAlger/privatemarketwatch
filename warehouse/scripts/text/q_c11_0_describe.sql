-- C11: the columns of the models cmp_class reads (no guessing of names)
select table_name, ordinal_position, column_name, data_type
from information_schema.columns
where table_name in ('int_class_corrected', 'int_class_position', 'int_text_class_read', 'int_text_class_held', 'int_class_text_rule',
                     'fact_observation', 'cmp_row_set', 'cmp_excluded_quarter', 'int_class_rollup_resolved')
order by table_name, ordinal_position
