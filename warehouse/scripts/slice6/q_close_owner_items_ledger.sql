-- Slice 6 close (2026-12-15): open and unclear owner items by whether a ledger finding already carries them. Read-only.
select state, coalesce(in_ledger, '(empty)') as in_ledger, count(*) as items
     , string_agg(case when coalesce(in_ledger, '') not in ('', 'no', 'false') then item_id end, ' ') as ids
from read_csv('docs/s10a_owner_items.csv', header = true, all_varchar = true)
where state in ('open', 'unclear')
group by all order by 1, 2
