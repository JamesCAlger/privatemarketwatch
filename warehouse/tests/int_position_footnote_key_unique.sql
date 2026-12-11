-- Key of int_position_footnote. Returns the duplicated keys.
select accession, context_id, footnote_key, count(*) as n
from {{ ref('int_position_footnote') }}
group by 1, 2, 3
having count(*) > 1
