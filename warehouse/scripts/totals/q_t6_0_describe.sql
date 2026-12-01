-- T6 diagnostic: the columns of the models T6 reads. Read-only. Run from warehouse/.
select table_name, list(column_name || ':' || data_type order by ordinal_position) as cols
from information_schema.columns
where table_name in ('int_block', 'int_block_member', 'int_block_open', 'int_aggregate', 'int_page_total_row',
    'int_field_corrected', 'int_row_corrected', 'fact_fund_period', 'stg_filed_fact_placement', 'int_page_position',
    'int_text_class_finding')
group by 1 order by 1
