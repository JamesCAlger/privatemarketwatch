-- T6 diagnostic: blocks of level total (or close_by fund_total) per fund, by schedule, label, kinds, close_by and status;
-- and the block-key duplicates (same cik, report_date, schedule_seq, block_key on two printed rows). Read-only. Run from
-- warehouse/.
select 'total' as part, b.cik, b.schedule_seq, coalesce(b.printed_label, '(none)')[1:60] as label
    , coalesce(array_to_string(a.kinds, '+'), '-') as kinds, a.recognised_by, b.close_by, b.membership_status
    , count(*) as blocks, count(distinct b.accession) as filings, min(b.report_date) as first, max(b.report_date) as last
from int_block b join int_aggregate a on a.accession = b.accession and a.context_id = b.context_id
where b.level = 'total' or b.close_by = 'fund_total'
group by all
union all
select 'dup', b.cik, b.schedule_seq, b.block_key[1:60], string_agg(b.row_index::varchar || ':' || coalesce(b.printed_label, '-')[1:30], ' | ')
    , b.accession, string_agg(b.membership_status, ','), cast(b.report_date as varchar), count(*), null, null, null
from int_block b
group by b.cik, b.report_date, b.accession, b.schedule_seq, b.block_key
having count(*) > 1
order by 1, 2, 3, 4
