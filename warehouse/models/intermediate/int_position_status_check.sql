-- The footnote statuses against the share the fund itself states (text slice F tasks F4 and F6, 2026-12-10). One row per
-- (accession, measure) of int_fund_stated_share. This is the first check of a status that does not come from reading the
-- same footnotes: the fund's own total.
--
-- computed_pct: from the published positions of the filing (int_footnote_position) and their corrected amounts
-- (int_field_corrected):
--   nonaccrual_share_fair_value       fair value of positions with status nonaccrual / fair value of all positions
--   nonaccrual_share_cost             the same on cost (positions with no cost are left out of both sums)
--   non_qualifying_share_total_assets fair value of positions with status non_qualifying / the fund's total assets
--                                     (stg_fund_financials)
-- difference_pp = computed_pct - stated_pct, in percentage points. tolerance_pp: half a unit of the last digit the fund
-- prints, plus 0.02.
-- check_status, a closed list:
--   tied                 abs(difference_pp) <= tolerance_pp
--   not_tied             outside the tolerance, and the fund's denominator is the one computed here
--   other_denominator    the fund states the share of something this model does not compute (debt and income-producing
--                        investments excluding joint ventures; total assets 'as calculated in accordance with regulatory
--                        requirements'): the difference is shown, and a small one is support, not a tie
--   no_denominator       total assets are not known for the filing
-- A tie says the statuses add up to the fund's figure; it does not say each position is right (two errors can offset).
with pos as (
    select p.accession, p.context_id
        , fv.value as fair_value
        , c.value as cost
    from {{ ref('int_footnote_position') }} p
    left join {{ ref('int_field_corrected') }} fv
        on fv.accession = p.accession and fv.context_id = p.context_id and fv.field = 'fair_value'
    left join {{ ref('int_field_corrected') }} c
        on c.accession = p.accession and c.context_id = p.context_id and c.field = 'cost'
)

, flagged as (
    select accession, context_id
        , bool_or(status_code = 'nonaccrual') as is_nonaccrual
        , bool_or(status_code = 'non_qualifying') as is_non_qualifying
    from {{ ref('int_position_status') }}
    group by 1, 2
)

, sums as (
    select
        p.accession
        , sum(p.fair_value) as fair_value_all
        , sum(p.fair_value) filter (where f.is_nonaccrual) as fair_value_nonaccrual
        , sum(p.cost) filter (where p.cost is not null) as cost_all
        , sum(p.cost) filter (where f.is_nonaccrual) as cost_nonaccrual
        , sum(p.fair_value) filter (where f.is_non_qualifying) as fair_value_non_qualifying
        , count(*) filter (where f.is_nonaccrual) as nonaccrual_positions
        , count(*) filter (where f.is_non_qualifying) as non_qualifying_positions
    from pos p
    left join flagged f on f.accession = p.accession and f.context_id = p.context_id
    group by 1
)

, computed as (
    select
        s.accession, s.measure, s.cik, s.report_date, s.denominator, s.pattern_id, s.stated_pct, s.stated_decimals
        , case s.measure
            when 'nonaccrual_share_fair_value' then 100.0 * coalesce(m.fair_value_nonaccrual, 0) / nullif(m.fair_value_all, 0)
            when 'nonaccrual_share_cost' then 100.0 * coalesce(m.cost_nonaccrual, 0) / nullif(m.cost_all, 0)
            when 'non_qualifying_share_total_assets'
                then 100.0 * coalesce(m.fair_value_non_qualifying, 0) / nullif(ff.total_assets, 0)
        end as computed_pct
        , case when s.measure like 'nonaccrual%' then m.nonaccrual_positions else m.non_qualifying_positions end
            as flagged_positions
        , 0.5 * power(10, -s.stated_decimals) + 0.02 as tolerance_pp
    from {{ ref('int_fund_stated_share') }} s
    left join sums m on m.accession = s.accession
    left join {{ ref('stg_fund_financials') }} ff on ff.cik = s.cik and ff.report_date = s.report_date
)

select
    accession
    , measure
    , cik
    , report_date
    , denominator
    , pattern_id
    , stated_pct
    , round(computed_pct, 3) as computed_pct
    , round(computed_pct - stated_pct, 3) as difference_pp
    , tolerance_pp
    , flagged_positions
    , case
        when computed_pct is null then 'no_denominator'
        when abs(computed_pct - stated_pct) <= tolerance_pp then 'tied'
        when denominator in ('total_investments') then 'not_tied'
        else 'other_denominator'
    end as check_status
from computed
