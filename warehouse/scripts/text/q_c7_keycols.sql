select table_name, column_name from information_schema.columns where column_name like '%text_key%' or column_name like '%key_text%' order by 1
