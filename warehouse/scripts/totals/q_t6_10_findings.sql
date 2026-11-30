-- T6: findings of int_block_finding per fund and kind (part 'count'), and every layout finding with its key, blocks,
-- filings, period range and membership sources (part 'layout'). Read-only. Run from warehouse/.
select 'count' as part, cik, finding_kind, null as layout_key, count(*) as findings, sum(blocks) as blocks
    , count(distinct finding_id) as ids, null as filings, null::date as first, null::date as last, null as source
from int_block_finding group by cik, finding_kind
union all
select 'layout', cik, finding_kind, layout_key, 1, blocks, null, len(accessions), first_report_date, last_report_date
    , membership_source[1:80]
from int_block_finding where finding_kind = 'layout_not_described'
order by part, cik, finding_kind, layout_key
