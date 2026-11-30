-- C5 (fix round 1): freshness rows per fund and kind (all keys, unique keys), and unique rows other than prefix_only
select cik, kind, count(*) as all_keys, count(*) filter (where key_is_unique) as unique_keys,
  count(*) filter (where key_is_unique and coalesce(difference_kind, '-') <> 'prefix_only') as unique_listed
from int_text_class_freshness group by all order by 1, 2
