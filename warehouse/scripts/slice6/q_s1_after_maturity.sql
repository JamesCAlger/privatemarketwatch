-- Slice 6 S1, after the build (2026-12-14): maturity_date in int_field_corrected by fund, basis, status, reason, action
-- and precision (int_maturity_precision: source and precision; null where there is no date). Every position after
-- corrections (int_row_corrected), published and not. Read-only.
with pos as (
    select accession, context_id, cik, is_published from main.int_row_corrected
)
select
    p.cik
    , case when p.is_published then 'published' else 'unpublished' end as basis
    , f.status
    , f.reason
    , f.action
    , mp.source
    , mp.precision
    , count(*) as positions
    , count(f.value_date) as with_date
from pos p
join main.int_field_corrected f on f.accession = p.accession and f.context_id = p.context_id and f.field = 'maturity_date'
left join main.int_maturity_precision mp on mp.accession = p.accession and mp.context_id = p.context_id
group by all
order by 1, 2, 3, 4, 5, 6, 7
