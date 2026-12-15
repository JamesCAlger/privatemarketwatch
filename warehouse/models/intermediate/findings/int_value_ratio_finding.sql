-- Slice 6 S6 (2026-12-14; plan S6): one finding per fund and group over int_value_ratio_detail: fair_value_over_cost; production's
-- X06 split in two by the unfunded-commitment footnote status (owner checkpoint 2, 2026-12-15): principal_usd_over_fair_value (rows
-- without the status, fix_only) and principal_usd_over_fair_value_unfunded_status (rows with it, disposable). The status is unchecked:
-- it sorts the rows and excuses none; every row stays in the detail. Columns: macro check_draft_finding. In the ledger since checkpoint 2.
-- seen: group_id, group_version (positions and fair value are size, never in seen). Kind: seed check_group.
{{ check_draft_finding('value_ratio', ref('int_value_ratio_detail')) }}
