-- Totals slice final fix wave (2026-12-01, ruling 23): the tie rate of determined blocks per filing role, split by what
-- decided the block's membership: the first part of int_block_check.membership_source. 'layout_rule' when it starts with
-- 'rule:' (one of the 27 per-fund layout rules, alone or with another rule); 'general_step' when it starts with
-- 'general:' (label_match, member_match, fund_total, with or without a rule added after it, and the ruling-17 fallbacks).
-- Determined = status ties or not_tied (line_item and no_membership are left out, as in the T5 acceptance count).
-- Caveat: the split is by the recorded source only. A rule-decided block can still depend on T4's general section closing
-- and page-top continuation; the query cannot see that. Read-only. Run from warehouse/.
with blk as (
    select filing_role
        , case when membership_source like 'rule:%' then 'layout_rule'
               when membership_source like 'general:%' then 'general_step'
               else 'other:' || membership_source end as decided_by
        , status
    from main.int_block_check
    where status in ('ties', 'not_tied')
)

select filing_role, decided_by
    , count(*) as determined
    , count(*) filter (where status = 'ties') as ties
    , count(*) filter (where status = 'not_tied') as not_tied
    , round(100.0 * count(*) filter (where status = 'ties') / count(*), 2) as tie_pct
from blk
group by grouping sets ((filing_role, decided_by), (filing_role))
order by filing_role, decided_by nulls last
