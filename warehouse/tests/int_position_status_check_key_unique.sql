-- Key of int_position_status_check. Returns the duplicated keys.
select accession, measure, count(*) as n
from {{ ref('int_position_status_check') }}
group by 1, 2
having count(*) > 1
