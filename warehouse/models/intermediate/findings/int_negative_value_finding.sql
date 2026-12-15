-- Slice 6 S6 (2026-12-14; plan S6): one finding per fund and group over int_negative_value_detail. Columns: macro check_draft_finding.
-- In the ledger since owner checkpoint 2 (2026-12-15). seen: group_id, group_version (positions and fair value are size, never in
-- seen). Kind: seed check_group (the two sign groups disposable_citation, the two principal groups fix_only).
{{ check_draft_finding('negative_value', ref('int_negative_value_detail')) }}
