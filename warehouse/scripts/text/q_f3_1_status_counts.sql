-- Text slice F task F3 (2026-12-10): position statuses, counted. Read only.
-- 1: (position, status) rows per fund and status by grade and route. 2: the three-way non-accrual read per fund.
-- 3: non-accrual positions per fund and report date.
select cik, status_code, count(*) as positions, count(distinct accession) as filings
    , count(*) filter (where grade = 'checked') as checked
    , count(*) filter (where routes = 'marker_only') as marker_only
    , count(*) filter (where routes = 'tag_only') as tag_only
from int_position_status group by 1, 2 order by 2, 1
;
select cik, nonaccrual_status, coalesce(unknown_reason, accruing_basis, grade) as detail, count(*) as positions
from int_position_nonaccrual group by 1, 2, 3 order by 1, 2, 3
;
select report_date
    , count(*) filter (where cik = '0001287750' and nonaccrual_status = 'nonaccrual') as ares
    , count(*) filter (where cik = '0001803498' and nonaccrual_status = 'nonaccrual') as bcred
    , count(*) filter (where cik = '0001812554' and nonaccrual_status = 'nonaccrual') as blue_owl
    , count(*) filter (where cik = '0001837532' and nonaccrual_status = 'nonaccrual') as apollo
    , count(*) filter (where cik = '0001838126' and nonaccrual_status = 'nonaccrual') as hps
from int_position_nonaccrual group by 1 order by 1
