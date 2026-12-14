-- Slice 6 S5 (2026-12-14; design note Part C, owner rulings 2026-12-14): the drawn loans whose all-in rate or spread is absent and
-- whose group is a ledger finding (seed absent_rate_group.in_ledger), one row per (accession, context_id, field). The rows behind
-- int_absent_rate_finding. Groups not listed here, and why, are in the seed's ledger_note (C2a and C2b wait for slice 8; C4 is an
-- unresolved value already; D3 is a fixed-rate loan; D4 is the same rows as C3a). Reads int_absent_rate_group only.
select
    accession
    , context_id
    , cik
    , report_date
    , field
    , group_id
    , rank
    , kind
    , version
    , nonaccrual_status
    , rate_text
    , fair_value
from {{ ref('int_absent_rate_group') }}
where in_ledger
