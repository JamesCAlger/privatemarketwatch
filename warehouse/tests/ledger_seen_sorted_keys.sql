-- Totals slice T8: THIS TEST IS STRUCTURAL. Every finding's seen is a JSON object with at least one key, its keys
-- sorted, its values text or null, so two seen texts are equal exactly when the numbers are (macro ledger_seen). Fails
-- with one row per finding and problem. Ceiling 0, error.
select finding_id, 'seen is not a JSON object' as problem
from {{ ref('ledger_finding') }}
where not coalesce(json_valid(seen), false) or json_type(seen) <> 'OBJECT'
union all
select finding_id, 'seen keys are not sorted, or none'
from {{ ref('ledger_finding') }}
where json_valid(seen) and (json_keys(seen) <> list_sort(json_keys(seen)) or len(json_keys(seen)) = 0)
union all
select f.finding_id, 'seen value is not text or null: ' || u.k
from {{ ref('ledger_finding') }} f, unnest(json_keys(f.seen)) as u(k)
where json_valid(f.seen) and json_type(f.seen, '$."' || u.k || '"') not in ('VARCHAR', 'NULL')
