select string_agg(column_name || ':' || data_type, ', ' order by ordinal_position) from information_schema.columns where table_name = 'stg_reading_rule'
