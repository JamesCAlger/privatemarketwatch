-- C5 (fix round 1): freshness rows per fund, kind, field and difference_kind: all keys and unique keys
select cik, kind, field, coalesce(difference_kind, '-') as difference_kind, count(*) as all_keys, count(*) filter (where key_is_unique) as unique_keys
from int_text_class_freshness group by all order by 1, 2, 3, 4
