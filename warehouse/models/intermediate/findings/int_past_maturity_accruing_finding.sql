-- Slice 6 S6 (2026-12-14; plan S6): one finding per fund over int_past_maturity_accruing_detail. Columns: macro check_draft_finding.
-- In the ledger since owner checkpoint 2 (2026-12-15). seen: group_id, group_version (positions and fair value are size, never in
-- seen). Kind: seed check_group.
{{ check_draft_finding('past_maturity_accruing', ref('int_past_maturity_accruing_detail')) }}
