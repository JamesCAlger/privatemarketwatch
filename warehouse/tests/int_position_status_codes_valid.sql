-- Every status a position carries is a status of seed footnote_status. Returns the offenders.
select accession, context_id, status_code
from {{ ref('int_position_status') }}
where status_code not in (select status_code from {{ ref('footnote_status') }})
