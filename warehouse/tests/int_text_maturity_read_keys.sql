-- Slice 6 S1 (2026-12-14): int_text_maturity_read has one row per (accession, context_id), a row for every position
-- with a printed row (int_page_position one_row), and value_date and precision set exactly when status is read.
-- Returns one row per problem. Ceiling 0, error.
select 'duplicate key' as problem, accession, context_id
from {{ ref('int_text_maturity_read') }}
group by accession, context_id
having count(*) > 1
union all
select 'position with a printed row has no row', p.accession, p.context_id
from {{ ref('int_page_position') }} p
anti join {{ ref('int_text_maturity_read') }} r on r.accession = p.accession and r.context_id = p.context_id
where p.placement_status = 'one_row'
union all
select 'value_date or precision not set exactly when read', accession, context_id
from {{ ref('int_text_maturity_read') }}
where (status = 'read') <> (value_date is not null) or (status = 'read') <> (precision is not null)
