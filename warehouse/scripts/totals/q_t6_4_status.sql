-- T6: blocks by status per fund and filing role (int_block_check), in the shape of T5's acceptance table (determined =
-- ties + not_tied + empty). Part 'hints': per fund, role and hint, the not_tied blocks carrying it (a block may carry
-- several). Part 'units': not_tied blocks by size of the difference in printing units. Read-only. Run from warehouse/.
select 'status' as part, cik, filing_role, null as hint
    , count(distinct accession) as filings, count(*) as blocks
    , count(*) filter (where status in ('ties', 'not_tied', 'empty')) as determined
    , count(*) filter (where status = 'ties') as ties
    , count(*) filter (where status = 'not_tied') as not_tied
    , count(*) filter (where status = 'empty') as empty
    , count(*) filter (where status = 'line_item') as line_item
    , count(*) filter (where status = 'no_membership') as no_membership
from int_block_check group by cik, filing_role
union all
select 'hints', cik, filing_role, h, null, count(*), null, null, null, null, null, null
from (select cik, filing_role, unnest(hints) as h from int_block_check where status = 'not_tied')
group by cik, filing_role, h
union all
select 'units', cik, filing_role
    , case when abs(difference_units) <= 2 then '<=2' when abs(difference_units) < 1000 then '<1000' else '>=1000' end
    , null, count(*), null, null, null, null, null, null
from int_block_check where status = 'not_tied' group by all
union all
select 'all', null, null, null, count(distinct accession), count(*)
    , count(*) filter (where status in ('ties', 'not_tied', 'empty'))
    , count(*) filter (where status = 'ties'), count(*) filter (where status = 'not_tied')
    , count(*) filter (where status = 'empty'), count(*) filter (where status = 'line_item')
    , count(*) filter (where status = 'no_membership')
from int_block_check
order by part desc, cik, filing_role, hint
