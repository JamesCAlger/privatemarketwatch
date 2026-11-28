-- Text slice L task L3 fix round 2: columns of the page cell and the held name rows. Read-only.
select table_name, string_agg(column_name, ', ' order by ordinal_position) as cols
from information_schema.columns
where table_name in ('int_page_name_cell', 'int_text_name_held', 'int_text_name_read', 'int_position_heading')
group by table_name
