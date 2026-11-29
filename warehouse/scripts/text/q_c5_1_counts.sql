-- C5: freshness rows per fund, kind and field: all keys and unique keys
select cik, kind, field, count(*) as all_keys, count(*) filter (where key_is_unique) as unique_keys, sum(positions_after) as positions_after
from int_text_class_freshness group by all order by 1, 2, 3
