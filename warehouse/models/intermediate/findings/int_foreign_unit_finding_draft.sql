-- Slice 6 S6 (2026-12-14; plan S6): DRAFT finding, not in the ledger until the owner has seen the counts (plan checkpoint 2; macro
-- check_draft_sources says why it is not named *_finding).
-- One finding per fund and field (fair_value, cost) over int_foreign_unit_detail. Columns: macro check_draft_finding.
-- Proposed seen when it enters the ledger: group_id, group_version.
{{ check_draft_finding('foreign_unit', ref('int_foreign_unit_detail')) }}
