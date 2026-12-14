-- Slice 6 S6 (2026-12-14): production's C04 on the warehouse. Every fund and report date with published equity positions (asset
-- category equity or stock): equity positions, with a share count, the share, and whether the check flags it (below 0.70). Read-only.
select cik, report_date, count(*) as equity_positions, count(*) filter (where coalesce(shares, 0) <> 0) as with_shares
     , round(count(*) filter (where coalesce(shares, 0) <> 0) / count(*), 3) as share
     , count(*) filter (where coalesce(shares, 0) <> 0) / count(*) < 0.70 as flagged
from int_observation
where regexp_matches(lower(coalesce(asset_category, '')), 'equity|stock') or lower(coalesce(index_classification, '')) in ('equity', 'equity_other')
group by all
order by cik, report_date
