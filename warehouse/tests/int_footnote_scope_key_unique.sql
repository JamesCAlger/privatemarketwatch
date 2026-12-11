-- Key of int_footnote_scope. Returns the duplicated keys.
select accession, footnote_key, count(*) as n
from {{ ref('int_footnote_scope') }}
group by 1, 2
having count(*) > 1
