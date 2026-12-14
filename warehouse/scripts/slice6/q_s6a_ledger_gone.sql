-- Slice 6 S6a (2026-12-14): the ledger findings of the before copy (see q_s6a_cells_moved.sql for the path) that the build after S6a
-- no longer produces, with their summary, and the count of ids in each and in both. Read-only.
attach 'C:\Users\alger\AppData\Local\Temp\claude\be9193ded94737c2\bf2443c1-2488-473d-b112-598696890912\scratchpad\before\warehouse_before.duckdb' as b (read_only);
select 'gone' as part, x.finding_id, x.cik, x.summary
from b.main.ledger_finding x
anti join main.ledger_finding a on a.finding_id = x.finding_id
union all
select 'new', a.finding_id, a.cik, a.summary
from main.ledger_finding a
anti join b.main.ledger_finding x on x.finding_id = a.finding_id
union all
select 'counts', null, null
     , 'before ' || (select count(*) from b.main.ledger_finding) || ', after ' || (select count(*) from main.ledger_finding)
       || ', in both ' || (select count(*) from main.ledger_finding a semi join b.main.ledger_finding x on x.finding_id = a.finding_id)
order by 1, 2
