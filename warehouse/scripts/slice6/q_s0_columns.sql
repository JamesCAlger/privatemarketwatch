-- Slice 6 S0: columns of the models the measurements read.
select table_name, string_agg(column_name || ':' || data_type, ', ' order by ordinal_position) as cols
from information_schema.columns
where table_schema = 'main' and table_name in (
  'int_field_corrected','int_row_corrected','int_class_corrected','int_page_position','int_page_cell_column',
  'int_page_column','int_page_column_filing','int_text_rate_read','int_position_status','int_rate_legs_check',
  'int_text_check_number_tag','dim_fund','int_text_rate_read_cell','int_page_cell')
group by 1 order by 1
