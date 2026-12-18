-- Slice 7 Part 2 Task 4 fix round 1: ledger_finding_row has one row per (finding_id, accession, context_id), the key facts.py and the
-- closure gates read it by. A duplicate (a position on two report dates under one finding, or two sources giving one finding the same
-- row) is listed with its count. Ceiling 0, error. 0 duplicates on the full build of 2026-12-18.
select finding_id, accession, context_id, count(*) as rows
from {{ ref('ledger_finding_row') }}
group by 1, 2, 3
having count(*) > 1
