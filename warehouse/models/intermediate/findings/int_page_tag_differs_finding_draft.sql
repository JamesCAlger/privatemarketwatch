-- Slice 6 S6 (2026-12-14; plan S6): DRAFT finding, not in the ledger until the owner has seen the counts (plan checkpoint 2; macro
-- check_draft_sources says why it is not named *_finding).
-- One finding per fund, published rate field and basis (accepted_read, proposed_read) over int_page_tag_differs_detail.
-- Columns: macro check_draft_finding.
-- Proposed seen when it enters the ledger: group_id, group_version.
{{ check_draft_finding('page_tag_differs', ref('int_page_tag_differs_detail')) }}
