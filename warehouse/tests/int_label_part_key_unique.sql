-- Text slice L task L3: one row per (accession, context_id, part, level) in int_label_part. Ceiling 0.
select accession, context_id, part, coalesce(level, -1) as level, count(*) as n
from {{ ref('int_label_part') }}
group by 1, 2, 3, 4 having count(*) > 1
