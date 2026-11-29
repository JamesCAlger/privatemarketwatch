-- Text slice L measurement 6, 2026-11-26: columns of stg_filed_fact. Read-only.
select string_agg(column_name, ', ' order by ordinal_position) from information_schema.columns where table_name = 'stg_filed_fact'
