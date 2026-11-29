select table_name, string_agg(column_name || ':' || data_type, ', ' order by ordinal_position) as cols
from information_schema.columns
where table_name in ('stg_filed_fact_placement','stg_filed_document_row','int_source_row','int_row_corrected','int_field_read','stg_filed_fact','int_page_schedule','int_page_cell_column','int_correction_application')
group by 1
