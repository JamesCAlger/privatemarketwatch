-- q_t0 copy of scratch/2026-11-30_totals_measure/q_t_0_describe.sql (self-contained, logic unchanged; BOM removed).
-- Measurement: column listing of the models read (support)
-- Rule set: none
-- Read-only: select only, no write.
-- Columns of the models the measurements read (DESCRIBE before writing queries).
select table_schema, table_name, string_agg(column_name || ':' || data_type, ', ' order by ordinal_position) cols
from information_schema.columns
where table_name in ('int_page_cell','int_page_position','int_position_heading','int_page_heading','int_page_schedule',
  'int_page_table','stg_filed_document_row','stg_filed_fact_placement','int_row_corrected','int_field_corrected',
  'int_source_row','int_name_corrected_page_cell','stg_fund_financials','int_context_feature','stg_filed_fact','stg_filed_context_member',
  'int_role_text','int_role_subtotal')
group by all order by table_name
