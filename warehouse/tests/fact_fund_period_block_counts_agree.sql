-- Totals slice T10: fact_fund_period's block numbers agree with int_block_check per fund and report date. Error,
-- ceiling 0. Recomputed here from int_block_check: the block counts by status, and the fund-total block's status (a
-- block of the first schedule whose printed value equals the filed total; null when none or when two differ). A
-- fund-date of the mart with no block must have null counts; a block at a date the mart does not have is listed by
-- tests/baseline_fact_fund_period_blocks_outside.sql, not here.
with checked as (
    select cik, report_date, count(*) as blocks
        , count(*) filter (where status = 'ties') as tied
        , count(*) filter (where status = 'not_tied') as not_tied
        , count(*) filter (where status in ('partial', 'empty')) as partial_or_empty
        , count(*) filter (where status = 'no_membership') as no_membership
        , count(*) filter (where status = 'line_item') as line_item
    from {{ ref('int_block_check') }}
    group by 1, 2
)

, fund_total as (
    select c.cik, c.report_date, case when count(distinct c.status) = 1 then any_value(c.status) end as status
    from {{ ref('int_block_check') }} c
    join {{ ref('fact_fund_period') }} f
        on f.cik = c.cik and f.report_date = c.report_date and c.filed_value = f.filed_total
    where c.schedule_seq = 1
    group by 1, 2
)

select f.cik, f.report_date
    , f.blocks, c.blocks as expected_blocks
    , f.fund_total_block_status, ft.status as expected_fund_total_block_status
from {{ ref('fact_fund_period') }} f
left join checked c on c.cik = f.cik and c.report_date = f.report_date
left join fund_total ft on ft.cik = f.cik and ft.report_date = f.report_date
where f.blocks is distinct from c.blocks
   or f.blocks_tied is distinct from c.tied
   or f.blocks_not_tied is distinct from c.not_tied
   or f.blocks_partial_or_empty is distinct from c.partial_or_empty
   or f.blocks_no_membership is distinct from c.no_membership
   or f.blocks_line_item is distinct from c.line_item
   or f.fund_total_block_status is distinct from ft.status
