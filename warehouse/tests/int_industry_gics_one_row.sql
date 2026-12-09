-- Text slice I task I5: int_industry_gics has exactly one row per position of int_industry_read: none missing, none twice (two
-- rules joined to one position would repeat it). Ceiling 0, error.
with g as (
    select accession, context_id, count(*) as n from {{ ref('int_industry_gics') }} group by 1, 2
)

select coalesce(r.accession, g.accession) as accession, coalesce(r.context_id, g.context_id) as context_id, g.n
from {{ ref('int_industry_read') }} r
full join g on g.accession = r.accession and g.context_id = r.context_id
where g.n is distinct from 1 or r.accession is null
