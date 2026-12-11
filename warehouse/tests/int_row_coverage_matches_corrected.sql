-- Row coverage (2026-12-01): int_row_coverage holds each published position after corrections exactly once. Fails with
-- one row per (accession, context_id) that is published and missing, present and not published, or present twice.
-- Ceiling 0, error.
with cov as (
    select accession, context_id, count(*) as n
    from {{ ref('int_row_coverage') }}
    group by 1, 2
)
, pub as (
    select accession, context_id
    from {{ ref('int_row_corrected') }}
    where is_published
)
select coalesce(c.accession, p.accession) as accession, coalesce(c.context_id, p.context_id) as context_id
    , coalesce(c.n, 0) as rows_in_coverage, p.accession is not null as is_published
from cov c
full outer join pub p on p.accession = c.accession and p.context_id = c.context_id
where c.n is distinct from 1 or p.accession is null
