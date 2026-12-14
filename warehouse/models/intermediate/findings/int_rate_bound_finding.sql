-- Slice 6 S6 (2026-12-14; plan S6): one finding per fund and rate field over int_rate_bound_detail. Columns: macro
-- check_draft_finding. In the ledger since owner checkpoint 2 (2026-12-15; macro ledger_finding_sources).
-- seen: group_id, group_version. A disposition holds while the condition and its thresholds are unchanged (raise the group's version
-- in seed check_group when they change); positions and fair value are size, never in seen. Kind: seed check_group.
{{ check_draft_finding('rate_bound', ref('int_rate_bound_detail')) }}
