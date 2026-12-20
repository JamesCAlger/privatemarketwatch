-- Slice 7 Part 2 final review (I5): THIS TEST IS STRUCTURAL. Seed ledger_judge_check holds at most one line per (check, outcome),
-- the key spec 1.2 needs. It restores, for the key of Task 2, the strength the dropped unique test on check had: a check switched
-- off stays off, because a later line cannot switch it on again, and two lines of one check and outcome cannot overlap. A second
-- dated line for the same check and outcome is refused until the owner rules that dated lines are wanted. Ceiling 0, error.
select "check" || ' ' || outcome as key_, count(*) as n
from {{ ref('ledger_judge_check') }}
group by "check", outcome
having count(*) > 1
