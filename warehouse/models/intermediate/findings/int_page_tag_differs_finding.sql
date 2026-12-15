-- Slice 6 S6 (2026-12-14; plan S6): one finding per fund, published rate field and basis (accepted_read, proposed_read) over
-- int_page_tag_differs_detail. Columns: macro check_draft_finding. In the ledger since owner checkpoint 2 (2026-12-15).
-- seen: group_id, group_version (positions and fair value are size, never in seen). Kind: seed check_group.
{{ check_draft_finding('page_tag_differs', ref('int_page_tag_differs_detail')) }}
