-- Totals slice T8: THIS TEST IS STRUCTURAL. The store is append-only (ledger/README.md). Fails with one row per:
--   a decision line whose decision_id is not in the recorded hash list (a line added without the record script)
--   a recorded hash with no decision line (a line deleted)
--   a line whose content no longer matches its hash (edited in place): content_hash recomputed from the fields
--     (macro ledger_decision_hash) differs from decision_id
--   a decision_id on two lines, or a hash recorded twice
-- Ceiling 0, error.
select decision_id, 'line hash not recorded' as problem, file_name
from {{ ref('stg_ledger_decision') }}
where seq is null
union all
select h.decision_id, 'recorded hash has no line', null
from {{ ref('stg_ledger_decision_hash') }} h
anti join {{ ref('stg_ledger_decision') }} d on d.decision_id = h.decision_id
union all
select decision_id, 'line content does not match its hash (edited in place)', file_name
from {{ ref('stg_ledger_decision') }}
where content_hash is distinct from decision_id
union all
select decision_id, 'decision_id on two lines', min(file_name)
from {{ ref('stg_ledger_decision') }}
group by decision_id having count(*) > 1
union all
select decision_id, 'hash recorded twice', null
from {{ ref('stg_ledger_decision_hash') }}
group by decision_id having count(*) > 1
