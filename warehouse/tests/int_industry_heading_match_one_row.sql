-- Text slice I task I1: int_industry_heading_match has exactly one row per published position (int_row_corrected
-- is_published): none missing, none twice (a duplicated heading or not_industry row would repeat a position). Ceiling 0, error.
with pos as (
    select accession, context_id from {{ ref('int_row_corrected') }} where is_published
)

, m as (
    select accession, context_id, count(*) as n from {{ ref('int_industry_heading_match') }} group by 1, 2
)

select coalesce(p.accession, m.accession) as accession, coalesce(p.context_id, m.context_id) as context_id, m.n
from pos p
full join m on m.accession = p.accession and m.context_id = p.context_id
where m.n is distinct from 1 or p.accession is null
