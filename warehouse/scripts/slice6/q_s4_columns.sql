-- Slice 6 S4 design: columns of the models the S4 measurements read. Read-only.
select table_name, string_agg(column_name || ':' || data_type, ', ' order by ordinal_position) as cols
from information_schema.columns
where table_schema = 'main' and table_name in (
  'int_observation_field','int_observation','int_text_rate_rule','int_text_cell','int_page_column',
  'int_page_column_filing','int_text_column_unit','int_page_cell_column','int_page_table','int_text_rate_read_cell','int_page_position','int_class_value_candidate','int_field_classed',
  'int_field_corrected','stg_reading_rule','int_class_position','int_page_schedule','int_text_reference_rate_read')
group by 1 order by 1
