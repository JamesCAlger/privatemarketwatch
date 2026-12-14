-- Slice 6 S8 (2026-12-15): the columns of the models the older finding sources read, to see which carry a row list. Read-only.
select table_name, string_agg(column_name, ', ' order by ordinal_position) as columns
from information_schema.columns
where table_schema = 'main'
  and table_name in ('int_text_rate_held', 'int_text_rate_constraint', 'int_text_class_held', 'int_text_class_constraint',
                     'int_text_name_held', 'int_name_corrected_constraint', 'int_industry_held', 'int_maturity_page_differs',
                     'int_row_coverage', 'int_block_check', 'int_page_total_row', 'int_observation')
group by 1
order by 1
