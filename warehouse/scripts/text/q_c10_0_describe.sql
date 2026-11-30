-- C10: columns of the models the class corrections read.
select table_name, string_agg(column_name || ' ' || data_type, ', ' order by ordinal_position) cols
from information_schema.columns
where table_name in ('int_class_position', 'int_class_rollup_resolved', 'int_correction_screen', 'stg_correction')
group by all
