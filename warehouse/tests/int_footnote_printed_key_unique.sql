-- Key of int_footnote_printed. Returns the duplicated keys.
select accession, footnote_key, count(*) as n
from {{ ref('int_footnote_printed') }}
group by 1, 2
having count(*) > 1
