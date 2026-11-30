select 'int_position_heading' t, column_name, column_type from (describe select * from int_position_heading)
union all select 'int_class_text_rule', column_name, column_type from (describe select * from int_class_text_rule)
union all select 'int_class_text_coverage', column_name, column_type from (describe select * from int_class_text_coverage)
union all select 'int_page_heading', column_name, column_type from (describe select * from int_page_heading)
