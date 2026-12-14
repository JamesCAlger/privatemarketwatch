-- Slice 6 S1, after the build (2026-12-14): cmp_rate outcomes and causes for maturity_date, per basis, with the count per
-- fund. Compare with the design note section 7 (published equal 51,042, production_empty 141; unpublished equal 8,084,
-- production_empty 2,385; no differs). Read-only.
select basis, outcome, coalesce(cause, '') || '|' || coalesce(cause_detail, '') as cause_key
    , count(*) as rows
    , count(*) filter (where cik = '0001287750') as ares
    , count(*) filter (where cik = '0001803498') as bcred
    , count(*) filter (where cik = '0001812554') as blue_owl
    , count(*) filter (where cik = '0001837532') as apollo
    , count(*) filter (where cik = '0001838126') as hps
from main.cmp_rate
where field = 'maturity_date'
group by all
order by 1, 2, 3
