-- Key of int_position_nonaccrual. Returns the duplicated keys.
select accession, context_id, count(*) as n
from {{ ref('int_position_nonaccrual') }}
group by 1, 2
having count(*) > 1
