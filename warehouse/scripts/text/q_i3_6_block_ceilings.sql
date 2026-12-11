-- Slice I task I3 part B: per fund, the totals ceilings part B can move: blocks of status no_membership and not_tied
-- (int_block_check; tests baseline_int_block_no_membership and baseline_int_block_not_tied) and layout_not_described findings
-- with their blocks (int_block_finding; test baseline_int_block_layout_not_described), and for HPS the no_membership blocks
-- left by innermost kind and label kind.
select 'status' as part, cik, status as what, count(*) as n, null::bigint as blocks
from int_block_check where status in ('no_membership', 'not_tied') group by all
union all
select 'layout_findings', cik, 'layout_not_described', count(*), sum(blocks)
from int_block_finding where finding_kind = 'layout_not_described' group by all
union all
select 'hps_no_membership', cik, coalesce(innermost_kind, '(null)') || ' / ' || label_kind, count(*), null
from int_block_check where cik = '0001838126' and status = 'no_membership' group by all
order by part, cik, what
