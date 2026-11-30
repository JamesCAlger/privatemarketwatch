-- C12: columns of the class models read by the fixture check queries (run on a fixture database)
select table_name, string_agg(column_name, ', ' order by ordinal_position) as cols
from information_schema.columns
where table_name in ('int_text_class_held', 'int_text_class_read', 'int_class_position', 'int_correction_class', 'int_class_corrected', 'int_text_class_source')
group by table_name
