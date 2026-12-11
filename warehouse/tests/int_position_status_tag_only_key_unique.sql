-- Key of int_position_status_tag_only. Returns the duplicated keys.
select accession, context_id, status_code, count(*) as n
from {{ ref('int_position_status_tag_only') }}
group by 1, 2, 3
having count(*) > 1
