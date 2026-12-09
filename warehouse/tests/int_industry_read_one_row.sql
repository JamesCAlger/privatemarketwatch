-- Text slice I task I2: int_industry_read has exactly one row per published position (int_row_corrected is_published): none
-- missing, none twice (a duplicated heading, label part, issuer or production row would repeat a position). Ceiling 0, error.
with pos as (
    select accession, context_id from {{ ref('int_row_corrected') }} where is_published
)

, r as (
    select accession, context_id, count(*) as n from {{ ref('int_industry_read') }} group by 1, 2
)

select coalesce(p.accession, r.accession) as accession, coalesce(p.context_id, r.context_id) as context_id, r.n
from pos p
full join r on r.accession = p.accession and r.context_id = p.context_id
where r.n is distinct from 1 or p.accession is null
