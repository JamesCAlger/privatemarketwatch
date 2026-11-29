-- C3: column lists of the models the C3 queries read (describe only).
select table_name, string_agg(column_name || ':' || data_type, ', ' order by ordinal_position) cols
from information_schema.columns
where table_name in ('int_name_corrected', 'int_position_heading', 'int_row_corrected', 'int_class_rollup_resolved', 'int_field_corrected', 'stg_reading_rule', 'int_page_heading')
group by 1 order by 1
