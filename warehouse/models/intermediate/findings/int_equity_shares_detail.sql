-- Slice 6 S6 (2026-12-14; production C04 ported by owner ruling after S0, pipeline/oracle_checks.py:849-878): one row per fund and
-- report date where fewer than var check_equity_shares_min_share (0.70) of the published equity positions have a share count, on the
-- final values (int_observation). A fund-level check: the row is a fund and date, not a position (accession and context_id null).
--   equity position  production's mask: asset_category containing equity or stock (case ignored), or index_classification equity or
--                    equity_other (case ignored). Here the warehouse's own class: asset_category EQUITY_COMMON and EQUITY_PREFERRED match.
--   share count      shares holds a value other than 0 (production: shares_held, missing read as 0, then not 0).
--   equity_positions, with_shares, share_with_shares   the counts and their share
--   positions, fair_value  the equity positions WITHOUT a share count on that date and their fair value (the finding's size)
-- Group share_count_below_share (seed check_group). The rows behind int_equity_shares_finding_draft. Reads the warehouse's own final
-- values only.
with eq as (
    select cik, report_date, shares, fair_value
    from {{ ref('int_observation') }}
    where regexp_matches(lower(coalesce(asset_category, '')), 'equity|stock')
       or lower(coalesce(index_classification, '')) in ('equity', 'equity_other')
)

, fund_date as (
    select
        cik
        , report_date
        , count(*) as equity_positions
        , count(*) filter (where coalesce(shares, 0) <> 0) as with_shares
        , count(*) filter (where coalesce(shares, 0) = 0) as without_shares
        , sum(fair_value) filter (where coalesce(shares, 0) = 0) as fair_value_without_shares
    from eq
    group by cik, report_date
)

select
    null::varchar as accession
    , null::varchar as context_id
    , cik
    , report_date
    , 'share_count_below_share' as group_id
    , equity_positions
    , with_shares
    , with_shares / equity_positions as share_with_shares
    , without_shares as positions
    , fair_value_without_shares as fair_value
    , cast(with_shares as varchar) || ' of ' || cast(equity_positions as varchar) || ' equity positions have a share count on '
      || cast(report_date as varchar) as example
from fund_date
-- the share against the threshold, as production compares it (rate >= min_rate passes; 0.7 x 10 in floating point is not 7)
where with_shares / equity_positions < {{ var('check_equity_shares_min_share') }}
