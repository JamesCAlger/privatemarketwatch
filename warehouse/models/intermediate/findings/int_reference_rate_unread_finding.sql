-- Slice 6 S7 (2026-12-15): one finding per fund over int_reference_rate_unread_detail (published positions whose printed reference-rate
-- code no rule maps and for which the final printed-rate read holds no reference rate; the owner's rewrite of the former warning test
-- baseline_int_text_reference_rate_code_not_mapped). Columns: macro check_draft_finding (finding_id md5('reference_rate_unread' | cik |
-- group_id)). In the ledger (macro ledger_finding_sources). seen: group_id, group_version. Kind: seed check_group (fix_only: a rule or a
-- reading is needed for the code).
{{ check_draft_finding('reference_rate_unread', ref('int_reference_rate_unread_detail')) }}
