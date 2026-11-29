-- C5: freshness rows per fund and kind (all keys, unique keys) and the same by field (q_c5_1)
select cik, kind, count(*) as all_keys, count(*) filter (where key_is_unique) as unique_keys
from int_text_class_freshness group by all order by 1, 2
