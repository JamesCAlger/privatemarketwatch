-- Slice 6 S7 (2026-12-15): one finding per fund and unparsed reason over int_label_unparsed_detail (published positions whose label no
-- rule could read; the former warning test baseline_int_label_unparsed). Columns: macro check_draft_finding (finding_id
-- md5('label_unparsed' | cik | group_id | unparsed_reason)). In the ledger (macro ledger_finding_sources). seen: group_id,
-- group_version: a disposition holds while the condition is unchanged; positions and fair value are size, never in seen. Kind: seed
-- check_group (fix_only: a label rule is needed).
{{ check_draft_finding('label_unparsed', ref('int_label_unparsed_detail')) }}
