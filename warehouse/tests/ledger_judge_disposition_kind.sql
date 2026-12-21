-- Slice 7 task 5 fix round 1: THIS TEST IS STRUCTURAL. A judges disposition may close only a finding of kind disposable or
-- disposable_citation, and a judges fix_recorded may sit only on fix_only or disposable_citation (ledger/record_decision.py build() refuses the rest; this catches a line written by hand with a matching
-- hash). One row per judges disposition whose finding is still produced (ledger_finding) and whose kind (ledger_finding_attribute)
-- is not one of the two. A finding no longer produced has no kind here and is not flagged. Ceiling 0, error.
select d.decision_id, 'judges closed a finding of kind ' || coalesce(a.kind, '(none)') || ': ' || d.finding_id as problem
from {{ ref('stg_ledger_decision') }} d
join {{ ref('ledger_finding') }} f on f.finding_id = d.finding_id
left join {{ ref('ledger_finding_attribute') }} a on a.finding_id = d.finding_id
where d.decided_by like 'judges:%' and d.kind = 'disposition'
  and a.kind is distinct from 'disposable' and a.kind is distinct from 'disposable_citation'
union all
select d.decision_id, 'judges recorded a fix on a finding of kind ' || coalesce(a.kind, '(none)') || ': ' || d.finding_id
from {{ ref('stg_ledger_decision') }} d
join {{ ref('ledger_finding') }} f on f.finding_id = d.finding_id
left join {{ ref('ledger_finding_attribute') }} a on a.finding_id = d.finding_id
where d.decided_by like 'judges:%' and d.kind = 'fix_recorded'
  and a.kind is distinct from 'fix_only' and a.kind is distinct from 'disposable_citation'
