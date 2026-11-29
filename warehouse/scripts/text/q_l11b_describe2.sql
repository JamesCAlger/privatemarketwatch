select table_name, string_agg(column_name || ':' || data_type, ', ' order by ordinal_position) as cols
from information_schema.columns
where table_name in ('int_field_corrected','int_field_rule','int_field_normalised')
group by 1
