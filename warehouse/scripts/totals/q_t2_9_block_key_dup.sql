-- Task T2 fix round 1: aggregates with twin_of null that share (accession, block_key), per fund and recognised_by, with
-- examples. Expected 0. Read-only.
with d as (
    select a.cik, a.recognised_by, a.accession, a.block_key, count(*) as n, string_agg(a.context_id, ', ') as contexts
    from int_aggregate a
    where a.twin_of is null
    group by 1, 2, 3, 4
    having count(*) > 1
)
select cik, recognised_by, count(*) as groups, sum(n) as rows_, any_value(block_key || ' [' || contexts || ']') as example
from d group by 1, 2 order by 1, 2
