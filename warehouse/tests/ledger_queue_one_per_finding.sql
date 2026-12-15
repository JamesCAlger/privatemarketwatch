-- Slice 6 S9 (2026-12-15): the queue covers the ledger exactly. Every ledger finding has exactly one row in
-- ledger_finding_attribute and every attribute row is a ledger finding; ledger_queue has exactly one row per row of ledger_state; a
-- kind is one of the five the reason and group seeds use, never null. One row per problem. Error.
with f as (select finding_id from {{ ref('ledger_finding') }})
, a as (select finding_id, count(*) as n from {{ ref('ledger_finding_attribute') }} group by 1)
, q as (select finding_id, count(*) as n from {{ ref('ledger_queue') }} group by 1)
select 'finding without exactly one attribute row' as problem, f.finding_id
from f left join a on a.finding_id = f.finding_id
where coalesce(a.n, 0) <> 1
union all
select 'attribute row for no finding', a.finding_id
from a where a.finding_id not in (select finding_id from f)
union all
select 'state row without exactly one queue row', s.finding_id
from {{ ref('ledger_state') }} s left join q on q.finding_id = s.finding_id
where coalesce(q.n, 0) <> 1
union all
select 'queue row for no state row', q.finding_id
from q where q.finding_id not in (select finding_id from {{ ref('ledger_state') }})
union all
select 'kind outside the list', finding_id
from {{ ref('ledger_finding_attribute') }}
where kind is not null and kind not in ('owner', 'fix_only', 'disposable', 'disposable_citation', 'to_confirm')
union all
-- Slice 6 close (2026-12-15, owner): every finding has a kind; the older sources take theirs from seed finding_kind_older.
select 'finding with no kind', finding_id
from {{ ref('ledger_finding_attribute') }}
where kind is null
