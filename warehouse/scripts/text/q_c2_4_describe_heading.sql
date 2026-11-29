-- Text slice C task C2 fix round 1: columns of int_position_heading and int_page_name_cell, read before the count queries.
select 'int_position_heading' as t, column_name, column_type from (describe int_position_heading)
union all
select 'int_page_name_cell', column_name, column_type from (describe int_page_name_cell)
