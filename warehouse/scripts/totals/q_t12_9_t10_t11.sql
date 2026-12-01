-- Totals slice T12, final counts: T10 (fact_fund_period, the reconciliation columns per fund) and T11 (cmp_block, the
-- comparison per fund; production-only misses by cause with their absolute production difference). Read-only. Run from
-- warehouse/.
select 'fact_fund_period' as part, cik, null as k
    , count(*) as fund_dates
    , sum(blocks) as blocks, sum(blocks_tied) as tied, sum(blocks_not_tied) as not_tied
    , sum(blocks_partial_or_empty) as partial_or_empty, sum(blocks_no_membership) as no_membership
    , sum(blocks_line_item) as line_item
    , count(*) filter (where basis = 'ex_cash') as ex_cash
    , count(*) filter (where fund_total_agreement = 'agree') as agree
    , count(*) filter (where fund_total_agreement = 'disagree') as disagree
    , count(*) filter (where blocks > 0) as dates_with_blocks
    , count(*) filter (where filed_total is not null and abs(published_row_difference) > 500000) as rowsum_not_tied
from main.fact_fund_period group by cik
union all
select 'note', cik, note, count(*), null, null, null, null, null, null, null, null, null, null, null
from (select cik, trim(unnest(string_split(reconciliation_note, ';'))) as note
      from main.fact_fund_period where reconciliation_note is not null)
group by cik, note
union all
select 'cmp_block', cik, comparison, count(*), null, null, null, null, null, null, null, null, null, null, null
from main.cmp_block group by cik, comparison
union all
select 'production_only', cik, production_miss_cause, count(*), cast(sum(abs(production_difference)) as bigint)
    , null, null, null, null, null, null, null, null, null, null
from main.cmp_block where comparison = 'production_only_miss' group by cik, production_miss_cause
order by part, cik, k
