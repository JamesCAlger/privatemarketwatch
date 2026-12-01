-- T11: columns of the models cmp_block reads. Read-only.
select table_name, list(column_name || ' ' || data_type order by ordinal_position) as cols
from information_schema.columns
where table_name in ('int_block', 'int_block_member', 'int_page_position', 'stg_filed_fact_placement', 'int_page_schedule',
                     'cmp_row_set', 'cmp_excluded_quarter', 'int_block_check')
group by 1 order by 1
