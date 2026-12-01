-- T6: are the finding id parts unique? (cik, report_date, schedule_seq, block_key, label_key) over every block of
-- int_block_check, and the groups that repeat (with their rows, labels and statuses). Read-only. Run from warehouse/.
select 'groups' as part, count(*) as n, null as detail
from (select distinct cik, report_date, schedule_seq, block_key, label_key from int_block_check)
union all select 'blocks', count(*), null from int_block_check
union all
select 'repeat', count(*), cik || ' ' || cast(report_date as varchar) || ' s' || cast(schedule_seq as varchar) || ' '
    || block_key[1:50] || ' [' || label_key || '] ' || string_agg(cast(row_index as varchar) || ':' || status, ',')
from int_block_check
group by cik, report_date, schedule_seq, block_key, label_key having count(*) > 1
order by 1, 3
