-- Text slice I task I6: int_industry_corrected has exactly one row per row of int_industry_read (one per published position): none
-- missing, none twice (several corrections of one position are grouped, not joined row by row). Ceiling 0, error.
with r as (
    select accession, context_id from {{ ref('int_industry_read') }}
)

, c as (
    select accession, context_id, count(*) as n from {{ ref('int_industry_corrected') }} group by 1, 2
)

select coalesce(r.accession, c.accession) as accession, coalesce(r.context_id, c.context_id) as context_id, c.n
from r
full join c on c.accession = r.accession and c.context_id = r.context_id
where c.n is distinct from 1 or r.accession is null
