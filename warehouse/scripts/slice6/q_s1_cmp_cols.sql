select string_agg(column_name, ', ' order by ordinal_position) from information_schema.columns where table_name = 'cmp_rate'
