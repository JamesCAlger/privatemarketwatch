-- Slice 6 S8 (2026-12-15): what the block and total-row findings carry to be sized by. Block findings by kind: count, how many have a
-- difference, a filed value, published members; the no-membership blocks behind the layout findings: how many have a filed value. Total
-- row findings: how many printed rows carry a printed fair value. Read-only.
select 'block_finding ' || finding_kind as what, count(*) as findings
    , count(difference) as with_difference, count(filed_value) as with_filed_value, sum(members_unpublished) as members_unpublished
from main.int_block_finding group by 1
union all
select 'no_membership blocks', count(*), count(difference), count(filed_value), null
from main.int_block_check where status = 'no_membership'
union all
select 'page_total_row_finding', count(*), count(printed_fair_value), sum(printed_rows), null
from main.int_page_total_row_finding
union all
select 'page_total_row flagged rows', count(*), count(printed_fair_value), null, null
from main.int_page_total_row where status in ('context_unresolved', 'context_not_aggregate')
order by 1
