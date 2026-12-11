-- Key of int_footnote_position (a position is of one origin only). Returns the duplicated keys.
select accession, context_id, count(*) as n
from {{ ref('int_footnote_position') }}
group by 1, 2
having count(*) > 1
