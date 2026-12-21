-- Slice 7 task 5 fix round 1: THIS TEST IS STRUCTURAL. Each line of seed ledger_judge_check has switched_off after
-- switched_on (the seed's column types make both real dates), and no (check, outcome, switched_on) occurs twice. Ceiling 0, error.
select "check", 'switched_off is not after switched_on' as problem
from {{ ref('ledger_judge_check') }}
where switched_off is not null and switched_off <= switched_on
union all
select "check" || ' ' || outcome || ' ' || cast(switched_on as varchar), 'a line is repeated for the same check, outcome and switched_on'
from {{ ref('ledger_judge_check') }}
group by "check", outcome, switched_on
having count(*) > 1
