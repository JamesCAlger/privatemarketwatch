-- Slice 6 S5 (2026-12-15; plan S5 "unresolved rows", spec 2.4): one finding per fund and role reader's reason over
-- int_unresolved_row_detail. Columns: macro check_draft_finding (finding_id md5('unresolved_row' | cik | group_id); no row, count or
-- date in it). In the ledger (macro ledger_finding_sources).
-- seen: group_id, group_version. A disposition holds for whichever rows fit the reason while its definition is unchanged; raise the
-- group's version in seed check_group when the condition changes. Rows and fair value are size, never in seen. Kind: seed check_group
-- (all fix_only: a row with no decided role needs a role rule or a reader change).
{{ check_draft_finding('unresolved_row', ref('int_unresolved_row_detail')) }}
