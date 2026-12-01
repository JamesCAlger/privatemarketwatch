-- T3: columns of the models int_page_total_row reads (read-only).
select table_name, string_agg(column_name || ':' || data_type, ', ' order by ordinal_position) cols
from information_schema.columns
where table_name in ('int_source_row', 'int_page_position', 'int_name_corrected_page_cell', 'int_page_cell', 'int_page_schedule',
  'int_page_table', 'int_text_name_finding', 'int_page_cell_column')
group by 1 order by 1
