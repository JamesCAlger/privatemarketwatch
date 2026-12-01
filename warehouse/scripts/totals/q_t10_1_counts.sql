-- T10: the reconciliation numbers of fact_fund_period per fund: fund-dates, blocks by status, fund-total block statuses,
-- agreement, notes; and the agreement computed with production's check (difference_to_filed_on_basis) for comparison
-- with T6. Read-only.
select cik
    , count(*) as fund_dates
    , sum(blocks) as blocks, sum(blocks_tied) as tied, sum(blocks_not_tied) as not_tied
    , sum(blocks_partial_or_empty) as partial_or_empty, sum(blocks_no_membership) as no_membership
    , sum(blocks_line_item) as line_item
    , count(*) filter (where basis = 'ex_cash') as ex_cash
    , count(*) filter (where fund_total_block_status = 'ties') as ftb_ties
    , count(*) filter (where fund_total_block_status = 'not_tied') as ftb_not_tied
    , count(*) filter (where fund_total_agreement = 'agree') as agree
    , count(*) filter (where fund_total_agreement = 'disagree') as disagree
    , count(*) filter (where fund_total_block_status is not null
        and (fund_total_block_status = 'ties') <> (abs(difference_to_filed_on_basis) <= 500000)) as disagree_prod_check
    , count(*) filter (where abs(published_row_difference) > 500000) as rowsum_not_tied
    , count(*) filter (where abs(published_row_difference - difference_to_filed_on_basis) > 0.5) as rowsum_differs_from_prod
    , string_agg(reconciliation_note || ' x' || 1, ' | ') filter (where reconciliation_note is not null) as notes
from fact_fund_period group by 1 order by 1
