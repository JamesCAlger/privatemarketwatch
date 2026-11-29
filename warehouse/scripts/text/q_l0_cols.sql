-- Text slice L measurement 0, 2026-11-26: column lists of the models slice L reads. Read-only.
select table_name, string_agg(column_name, ', ' order by ordinal_position) as cols
from information_schema.columns
where table_name in ('int_context_feature', 'int_page_position', 'int_page_cell', 'int_page_column', 'int_page_cell_column',
    'int_position_heading', 'int_page_heading', 'stg_holdings', 'cmp_row_set', 'stg_correction', 'int_correction_application',
    'int_field_corrected', 'stg_reading_rule', 'stg_filed_context_member', 'int_text_cell', 'int_source_row', 'stg_filed_document_row')
group by 1 order by 1
