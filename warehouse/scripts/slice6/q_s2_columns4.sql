select table_name, string_agg(column_name, ', ' order by ordinal_position) as cols from information_schema.columns
where table_schema='main' and table_name in ('int_industry_corrected','int_industry_read','cmp_rate','int_position_nonaccrual') group by 1
