-- One row per published position and no other. Returns the offenders.
select accession, context_id, count(s) as status_rows, count(p) as position_rows
from (
    select accession, context_id, 1 as s, null::integer as p from {{ ref('int_position_commitment_status') }}
    union all
    select accession, context_id, null::integer, 1 from {{ ref('int_row_corrected') }} where is_published
)
group by 1, 2
having count(s) <> 1 or count(p) <> 1
