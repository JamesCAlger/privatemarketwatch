-- Key of int_footnote_placement. Returns the duplicated keys.
select accession, footnote_key, count(*) as n
from {{ ref('int_footnote_placement') }}
group by 1, 2
having count(*) > 1
