-- C9 fix round 1: the columns of int_text_class_source and int_position_heading (guard before the R1d heading-alone test).
select table_name, column_name, data_type from information_schema.columns
where table_name in ('int_text_class_source', 'int_position_heading') order by table_name, ordinal_position
