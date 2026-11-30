-- Totals slice T8: THIS TEST IS STRUCTURAL. A disposition carries evidence (a page citation or a query name): fails with
-- one row per disposition whose evidence is missing or blank. Ceiling 0, error.
select decision_id, finding_id
from {{ ref('stg_ledger_decision') }}
where kind = 'disposition' and trim(coalesce(evidence, '')) = ''
