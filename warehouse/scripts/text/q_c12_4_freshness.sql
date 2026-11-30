-- C12 final counts, table 4: the freshness rows (int_text_class_freshness) per kind and fund: all keys, unique keys, and the rows of the
-- owner list (unique keys, difference_kind not prefix_only).
select kind, cik, count(*) as rows_all, count(*) filter (where key_is_unique) as rows_unique,
       count(*) filter (where key_is_unique and coalesce(difference_kind, '') <> 'prefix_only') as owner_list_rows
from int_text_class_freshness group by all order by 1, 2
