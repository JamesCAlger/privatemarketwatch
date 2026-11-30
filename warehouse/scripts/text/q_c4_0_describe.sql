-- C4: columns of the models the class read uses
select table_name, column_name, data_type
from information_schema.columns
where table_name in ('int_text_name_read','int_position_heading','int_page_heading','int_label_part','int_source_row','int_name_corrected','int_name_corrected_page_cell','int_class_text_rule','int_class_rollup_resolved','int_row_corrected','int_page_position','class_category','class_lien','class_type','int_page_name_cell')
order by table_name, ordinal_position
