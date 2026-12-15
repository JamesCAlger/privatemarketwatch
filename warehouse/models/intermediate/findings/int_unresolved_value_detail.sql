-- Slice 6 S5 (2026-12-14; plan S5 "unresolved values", spec 2.3 items 3 and 4): the unresolved values that are ledger findings, one
-- row per (accession, context_id, field). The rows behind int_unresolved_value_finding: every value of int_unresolved_reason whose
-- reason is in the ledger (seed unresolved_reason.in_ledger). Left out, each for a stated reason in the seed's ledger_note:
-- owner_rule_pending (carried by int_owner_rule_pending_finding) and margin_reading_no_all_in (owner 2026-12-14: slice 8).
-- fair_value is the position's published fair value, for the finding's size. Reads int_unresolved_reason only.
select
    accession
    , context_id
    , cik
    , report_date
    , field
    , reason_id
    , rank
    , kind
    , version
    , reader_reason
    , fair_value
from {{ ref('int_unresolved_reason') }}
where in_ledger
