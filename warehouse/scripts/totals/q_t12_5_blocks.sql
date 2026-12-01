-- Totals slice T12, final counts: blocks by status per fund and filing role (the acceptance table: fitted / seen /
-- holdout), per fund, and in all (int_block_check; determined = ties + not_tied + partial + empty); hints on the misses
-- per fund (a block may carry several); block findings per fund and kind (int_block_finding). Read-only. Run from
-- warehouse/.
with s as (
    select cik, filing_role, accession, status from main.int_block_check
)
, t as (
    select 'by_role' as part, cik, filing_role as k, count(distinct accession) as filings, count(*) as blocks
        , count(*) filter (where status in ('ties', 'not_tied', 'partial', 'empty')) as determined
        , count(*) filter (where status = 'ties') as ties
        , count(*) filter (where status = 'not_tied') as not_tied
        , count(*) filter (where status in ('partial', 'empty')) as partial_or_empty
        , count(*) filter (where status = 'line_item') as line_item
        , count(*) filter (where status = 'no_membership') as no_membership
    from s group by cik, filing_role
    union all
    select 'by_fund', cik, null, count(distinct accession), count(*)
        , count(*) filter (where status in ('ties', 'not_tied', 'partial', 'empty'))
        , count(*) filter (where status = 'ties'), count(*) filter (where status = 'not_tied')
        , count(*) filter (where status in ('partial', 'empty')), count(*) filter (where status = 'line_item')
        , count(*) filter (where status = 'no_membership')
    from s group by cik
    union all
    select 'by_role_all', null, filing_role, count(distinct accession), count(*)
        , count(*) filter (where status in ('ties', 'not_tied', 'partial', 'empty'))
        , count(*) filter (where status = 'ties'), count(*) filter (where status = 'not_tied')
        , count(*) filter (where status in ('partial', 'empty')), count(*) filter (where status = 'line_item')
        , count(*) filter (where status = 'no_membership')
    from s group by filing_role
    union all
    select 'all', null, null, count(distinct accession), count(*)
        , count(*) filter (where status in ('ties', 'not_tied', 'partial', 'empty'))
        , count(*) filter (where status = 'ties'), count(*) filter (where status = 'not_tied')
        , count(*) filter (where status in ('partial', 'empty')), count(*) filter (where status = 'line_item')
        , count(*) filter (where status = 'no_membership')
    from s
)
select part, cik, k, filings, blocks, determined, ties, not_tied, partial_or_empty, line_item, no_membership from t
union all
select 'hint', cik, h, null, count(*), null, null, null, null, null, null
from (select cik, unnest(hints) as h from main.int_block_check where status = 'not_tied') group by cik, h
union all
select 'finding', cik, finding_kind, null, count(*), null, null, null, null, null, sum(blocks)
from main.int_block_finding group by cik, finding_kind
order by part, cik, k
