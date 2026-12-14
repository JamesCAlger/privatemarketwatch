-- Slice 6 S4p (measurement of the owner's "page over tag" ruling): columns of the models the measurement reads. Read-only.
select table_name, string_agg(column_name || ':' || data_type, ', ' order by ordinal_position) as cols
from information_schema.columns
where table_schema = 'main' and table_name in ('int_text_check_number_tag', 'int_text_rate_read', 'int_page_name_cell',
  'int_page_name_rule', 'int_text_maturity_read', 'int_label_part', 'int_text_rate_proposed', 'int_rate_normalised')
group by 1 order by 1
