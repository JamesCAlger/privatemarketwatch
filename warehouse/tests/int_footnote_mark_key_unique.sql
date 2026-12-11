-- Key of int_footnote_mark. Returns the duplicated keys.
select accession, context_id, label, mark_place, count(*) as n
from {{ ref('int_footnote_mark') }}
group by 1, 2, 3, 4
having count(*) > 1
