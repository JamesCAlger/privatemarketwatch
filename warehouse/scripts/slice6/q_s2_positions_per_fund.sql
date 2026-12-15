-- Slice 6 S2: positions per fund in int_observation (one row per published position), quarters, and the count of published positions in
-- int_row_corrected beside it. Read-only.
with wide as (
    select cik, count(*) as positions, count(distinct report_date) as quarters, min(report_date) as first_date,
        max(report_date) as last_date
    from int_observation group by 1
)
, spine as (
    select cik, count(*) as published from int_row_corrected where is_published group by 1
)
select w.*, s.published, w.positions - s.published as difference
from wide w full outer join spine s using (cik)
union all
select 'all', (select count(*) from int_observation), null, null, null,
    (select count(*) from int_row_corrected where is_published), null
order by 1
