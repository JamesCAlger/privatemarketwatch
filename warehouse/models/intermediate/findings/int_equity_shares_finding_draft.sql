-- Slice 6 S6 (2026-12-14; plan S6): DRAFT finding, not in the ledger until the owner has seen the counts (plan checkpoint 2; macro
-- check_draft_sources says why it is not named *_finding). One finding per fund and report date over int_equity_shares_detail (a
-- fund-level check: positions and fair value are the equity positions with no share count). Columns: macro check_draft_finding, plus
-- equity_positions, with_shares and share_with_shares of the detail row.
-- Proposed seen when it enters the ledger: group_id, group_version, equity_positions, with_shares (a disposition reopens when the
-- counts move).
with f as (
    {{ check_draft_finding('equity_shares', ref('int_equity_shares_detail')) }}
)

select f.*, d.equity_positions, d.with_shares, d.share_with_shares
from f
join {{ ref('int_equity_shares_detail') }} d on d.cik = f.cik and d.report_date = f.report_date and d.group_id = f.group_id
