-- Slice 7 task 5 fix round 1: THIS TEST IS STRUCTURAL. Each line of seed ledger_judge_check has switched_off after
-- switched_on (the seed's column types make both real dates). Ceiling 0, error.
select "check", 'switched_off is not after switched_on' as problem
from {{ ref('ledger_judge_check') }}
where switched_off is not null and switched_off <= switched_on
