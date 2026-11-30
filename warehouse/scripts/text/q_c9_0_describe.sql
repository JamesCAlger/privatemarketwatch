-- C9: columns of the models the candidates read (int_field_corrected, int_class_position, int_text_rate_read).
select table_name, column_name, data_type
from information_schema.columns
where table_name in ('int_field_corrected', 'int_class_position', 'int_text_rate_read')
order by table_name, ordinal_position
