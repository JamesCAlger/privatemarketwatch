-- Totals slice T8: THIS TEST IS STRUCTURAL. A disposition carries evidence (a page citation or a query name): fails with
-- one row per disposition whose evidence is missing or blank. Ceiling 0, error.
select decision_id, finding_id
from {{ ref('stg_ledger_decision') }}
where kind = 'disposition' and trim(coalesce(evidence, '')) = ''
union all
-- Also catch a matching but ineligible disposition written outside the CLI.
select s.deciding_decision_id, s.finding_id
from {{ ref('ledger_state') }} s
join {{ ref('ledger_finding_attribute') }} a using (finding_id)
where s.deciding_kind = 'disposition' and s.deciding_seen = s.seen
  and a.kind in ('fix_only', 'to_confirm')
