-- Totals slice T10: every null among fact_fund_period's reconciliation numbers carries its reason in
-- reconciliation_note. Error, ceiling 0. filed_total null -> no_filed_total; published_row_sum or basis null ->
-- no_rows_read; published_row_difference null -> no_filed_total or no_rows_read; blocks (and its split by status) null
-- -> no_blocks; fund_total_block_status null -> no_filed_total, no_blocks, no_fund_total_block, unresolved_total_row or
-- candidates_differ; fund_total_agreement null -> one of those, no_rows_read, or fund_total_block_unchecked. The reverse guard: a
-- note never names a reason whose column is not null, so a note cannot be stamped on every row to pass.
with noted as (
    select *, coalesce(string_split(reconciliation_note, '; '), []) as notes from {{ ref('fact_fund_period') }}
)

select cik, report_date, reconciliation_note
from noted
where (filed_total is null and not list_contains(notes, 'no_filed_total'))
   or ((published_row_sum is null or basis is null) and not list_contains(notes, 'no_rows_read'))
   or (published_row_difference is null and not list_has_any(notes, ['no_filed_total', 'no_rows_read']))
   or ((blocks is null or blocks_tied is null or blocks_not_tied is null or blocks_partial_or_empty is null
        or blocks_no_membership is null or blocks_line_item is null) and not list_contains(notes, 'no_blocks'))
   or (fund_total_block_status is null and not list_has_any(notes,
        ['no_filed_total', 'no_blocks', 'no_fund_total_block', 'unresolved_total_row', 'candidates_differ']))
   or (fund_total_agreement is null and not list_has_any(notes,
        ['no_filed_total', 'no_rows_read', 'no_blocks', 'no_fund_total_block', 'unresolved_total_row', 'candidates_differ',
         'fund_total_block_unchecked']))
   or (list_contains(notes, 'no_filed_total') and filed_total is not null)
   or (list_contains(notes, 'no_rows_read') and published_row_sum is not null)
   or (list_contains(notes, 'no_blocks') and blocks is not null)
   or (list_has_any(notes, ['no_fund_total_block', 'unresolved_total_row', 'candidates_differ'])
       and fund_total_block_status is not null)
   or (list_contains(notes, 'fund_total_block_unchecked') is distinct from
       coalesce(fund_total_block_status not in ('ties', 'not_tied'), false))
   or (list_contains(notes, 'fund_total_block_unchecked') and fund_total_agreement is not null)
