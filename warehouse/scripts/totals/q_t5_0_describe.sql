-- T5 diagnostic: the columns of the models T5 reads. Read-only. Run from warehouse/.
select table_name, list(column_name || ':' || data_type order by ordinal_position) as cols
from information_schema.columns
where table_name in ('int_page_total_row', 'int_page_heading_close', 'int_position_heading', 'int_page_position',
    'int_row_corrected', 'int_field_corrected', 'int_name_corrected', 'int_name_corrected_page_cell', 'int_aggregate',
    'int_page_heading_total', 'int_page_schedule', 'int_page_cell', 'stg_reading_rule')
group by 1 order by 1
