-- T6 fix round 1: block identity (ruling 19). Part 'from': blocks per fund, schedule ordinal and how the schedule
-- identity was decided (schedule_seq = the fallback, counted). Part 'ids': blocks, distinct block ids, blocks with an
-- id_label_key. Part 'changed': block findings whose id differs from the id of the first T6 commit (md5 of cik, date,
-- schedule ordinal, block key and label key). Part 'inside': not_tied blocks with the hint equals_row_in_block. Read-only.
-- Run from warehouse/.
select 'from' as part, cik, cast(schedule_seq as varchar) || ' ' || schedule_identity_from || ' ' || schedule_identity as detail
    , count(*) as n, count(distinct accession) as filings
from int_block_check group by all
union all
select 'ids', null, 'blocks / ids / with id_label_key', count(*), count(distinct block_id) from int_block_check
union all
select 'ids', null, 'with id_label_key', count(*) filter (where id_label_key is not null), null from int_block_check
union all
select 'changed', cik, finding_kind, count(*) filter (where finding_id <> left(md5('block|' || cik || '|'
        || cast(report_date as varchar) || '|' || cast(schedule_seq as varchar) || '|' || block_key || '|' || label_key), 16))
    , count(*)
from int_block_finding where finding_kind <> 'layout_not_described' group by all
union all
select 'inside', cik, cast(report_date as varchar) || ' row ' || row_index || ' ' || round(difference_units, 1) || ' '
        || array_to_string(hints, ',') || ' | ' || array_to_string(hint_rows, '; ')[1:90], null, null
from int_block_check where list_contains(hints, 'equals_row_in_block')
union all
select 'status', cik, status, count(*), null from int_block_check group by all
order by 1, 2, 3
