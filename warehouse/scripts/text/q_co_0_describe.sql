-- Owner rulings of 2026-11-30: the columns of the models the measurements read (read-only).
select table_name, column_name, data_type
from information_schema.columns
where table_name in ('int_class_position', 'int_text_class_read', 'int_text_class_source', 'class_category', 'class_rollup',
                     'int_class_rollup_resolved', 'cmp_class', 'int_class_value_candidate', 'int_text_class_constraint')
order by table_name, ordinal_position
