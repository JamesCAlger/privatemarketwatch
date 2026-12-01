-- Task T2: column names of the inputs the aggregate table reads. Read-only.
select table_name, string_agg(column_name || ' ' || data_type, ', ' order by ordinal_position) as columns
from information_schema.columns
where table_name in ('stg_filed_context', 'stg_filed_context_member', 'stg_filed_fact', 'stg_reading_rule', 'int_row_corrected', 'int_field_corrected')
group by 1
order by 1
