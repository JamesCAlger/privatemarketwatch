-- Text slice L final fix wave (2026-11-28, ruling 34): the two published bases reconciled per fund. Page basis = positions with a printed
-- published row (int_page_name_cell, the read's is_published); corrected basis = positions published after corrections (int_row_corrected,
-- the one published basis for names). The gap = positions with no printed row; their int_name_corrected rows by field, status and reason.
-- page_not_corrected = printed positions not published after corrections (must be 0). Read-only.
with rc as (select cik, accession, context_id from int_row_corrected where is_published)
, pc as (select cik, accession, context_id from int_page_name_cell)
, basis as (
    select coalesce(rc.cik, pc.cik) as cik, rc.context_id is not null as in_corrected, pc.context_id is not null as in_page
    from rc full join pc on pc.accession = rc.accession and pc.context_id = rc.context_id
)
select 'basis' as part, cik, count(*) filter (where in_corrected) as corrected_basis, count(*) filter (where in_page) as page_basis
    , count(*) filter (where in_corrected and not in_page) as no_page_row, count(*) filter (where in_page and not in_corrected) as page_not_corrected
    , null::varchar as field, null::varchar as status, null::varchar as reason
from basis group by cik
union all
select 'basis', 'ALL', count(*) filter (where in_corrected), count(*) filter (where in_page)
    , count(*) filter (where in_corrected and not in_page), count(*) filter (where in_page and not in_corrected), null, null, null
from basis
union all
select 'no_page_row_rows', n.cik, count(*), count(n.value), null, null, n.field, n.status, n.reason
from int_name_corrected n
where n.is_published and not n.has_page_row
group by all
order by 1, 2, 7, 8, 9
