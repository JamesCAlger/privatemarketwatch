-- Slice 6 S6 (2026-12-14; plan S6): one finding per fund and report date over int_equity_shares_detail (a fund-level check: positions
-- and fair value are the equity positions with no share count). Columns: macro check_draft_finding, plus equity_positions,
-- with_shares and share_with_shares of the detail row. In the ledger since owner checkpoint 2 (2026-12-15).
-- seen: group_id, group_version. The fund and date are in the id and in report_date, so each fund-date is its own finding; the counts
-- are not in seen (brief of 2026-12-15: a check's seen is its group and version, not a row count), so a disposition on a fund-date
-- holds while the condition is unchanged even if a re-filing moves the counts. Kind: seed check_group.
with f as (
    {{ check_draft_finding('equity_shares', ref('int_equity_shares_detail')) }}
)

select f.*, d.equity_positions, d.with_shares, d.share_with_shares
from f
join {{ ref('int_equity_shares_detail') }} d on d.cik = f.cik and d.report_date = f.report_date and d.group_id = f.group_id
