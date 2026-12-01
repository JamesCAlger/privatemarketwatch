-- T9: columns of the page models the bundles read
select 'int_page_cell' as t, column_name, column_type from (describe select * from int_page_cell)
union all select 'int_page_position', column_name, column_type from (describe select * from int_page_position)
union all select 'int_page_total_row', column_name, column_type from (describe select * from int_page_total_row)
union all select 'int_page_table', column_name, column_type from (describe select * from int_page_table)
union all select 'int_page_cell_column', column_name, column_type from (describe select * from int_page_cell_column)
union all select 'int_page_column', column_name, column_type from (describe select * from int_page_column)
union all select 'int_page_schedule', column_name, column_type from (describe select * from int_page_schedule)
union all select 'int_field_corrected', column_name, column_type from (describe select * from int_field_corrected)
