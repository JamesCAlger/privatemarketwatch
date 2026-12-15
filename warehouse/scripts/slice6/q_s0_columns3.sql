select table_name, string_agg(column_name, ', ' order by ordinal_position) as cols from information_schema.columns
where table_schema = 'main' and table_name in ('reference_rate_name','reference_rate','int_text_reference_rate_read') group by 1
