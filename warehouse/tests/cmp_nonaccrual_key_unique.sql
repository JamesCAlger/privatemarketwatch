-- Key of cmp_nonaccrual. Returns the duplicated keys.
select accession, context_id, count(*) as n
from {{ ref('cmp_nonaccrual') }}
group by 1, 2
having count(*) > 1
