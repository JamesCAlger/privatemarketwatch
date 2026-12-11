-- Text slice I task I8 (2026-12-07): the industry shares of each fund and report date, on the warehouse's row coverage basis
-- (controller ruling 2026-12-07: the fund-period shares are computed on int_row_coverage, not on fact_observation, whose rows are
-- production's). One row per (cik, report_date) of int_row_coverage. fact_fund_period carries the shares (left join); this model
-- exists so the arithmetic is unit-tested and built in the CI fixture, where the marts are not built.
--
-- Basis: the absolute fair value of int_row_coverage (published positions after corrections, with cash rows, the corrected fair
-- value where normalised or corrected), the basis of fact_fund_period's coverage_share_* columns. A position with no counted value
-- (fair_value null) is in neither numerator nor denominator. Every share is null when the denominator is 0 or null.
--   fair_value_abs                        the denominator: sum of abs(fair_value) over the fund-period's published positions
--   industry_share_printed                share with a printed industry after corrections (int_industry_corrected.industry_text)
--   industry_share_filled                 share with an industry_filled (printed, or the same issuer's printed industry in this
--                                         or another filing of the fund)
--   industry_share_checked                share graded checked (int_industry_corrected.grade): the rows tie to the filer's
--                                         industry subtotal; not that the industry is right
--   industry_share_checked_label          the checked share by the route of the deciding block (int_industry_read.checked_by):
--   industry_share_checked_member_string  label, member_string (the only route where the block's name is a test independent
--   industry_share_checked_member_rule    of the heading read) and member_rule. The three sum to industry_share_checked.
--   industry_share_text_sector            share with a text sector (int_industry_gics.text_gics_sector; every rule is a draft)
--   industry_share_company_sector         share with a company sector (int_industry_company_gics.company_gics_sector,
--                                         production's label)
-- Each industry input is reduced to one row per position first (flags OR-ed, one route per position: member_string, then label,
-- then member_rule, the order of the deciding block since 2026-12-08), so a position with two readings is counted once.
with cov as (
    select cik, report_date, accession, context_id, abs(fair_value) as fair_value_abs
    from {{ ref('int_row_coverage') }}
)

, corrected as (
    select accession, context_id
        , bool_or(industry_text is not null) as has_printed
        , bool_or(industry_filled is not null) as has_filled
        , bool_or(grade = 'checked') as is_checked
    from {{ ref('int_industry_corrected') }}
    group by 1, 2
)

, route as (
    select accession, context_id
        , case min(case checked_by when 'member_string' then 1 when 'label' then 2 when 'member_rule' then 3 end)
            when 1 then 'member_string' when 2 then 'label' when 3 then 'member_rule' end as checked_by
    from {{ ref('int_industry_read') }}
    where grade = 'checked'
    group by 1, 2
)

, text_sector as (
    select accession, context_id, bool_or(text_gics_sector is not null) as has_text_sector
    from {{ ref('int_industry_gics') }}
    group by 1, 2
)

, company_sector as (
    select accession, context_id, bool_or(company_gics_sector is not null) as has_company_sector
    from {{ ref('int_industry_company_gics') }}
    group by 1, 2
)

, flagged as (
    select
        cv.cik
        , cv.report_date
        , cv.fair_value_abs
        , coalesce(c.has_printed, false) as has_printed
        , coalesce(c.has_filled, false) as has_filled
        , coalesce(c.is_checked, false) as is_checked
        , case when c.is_checked then r.checked_by end as checked_by
        , coalesce(t.has_text_sector, false) as has_text_sector
        , coalesce(s.has_company_sector, false) as has_company_sector
    from cov cv
    left join corrected c on c.accession = cv.accession and c.context_id = cv.context_id
    left join route r on r.accession = cv.accession and r.context_id = cv.context_id
    left join text_sector t on t.accession = cv.accession and t.context_id = cv.context_id
    left join company_sector s on s.accession = cv.accession and s.context_id = cv.context_id
)

select
    cik
    , report_date
    , sum(fair_value_abs) as fair_value_abs
    , cast(coalesce(sum(fair_value_abs) filter (where has_printed), 0) / nullif(sum(fair_value_abs), 0) as double)
        as industry_share_printed
    , cast(coalesce(sum(fair_value_abs) filter (where has_filled), 0) / nullif(sum(fair_value_abs), 0) as double)
        as industry_share_filled
    , cast(coalesce(sum(fair_value_abs) filter (where is_checked), 0) / nullif(sum(fair_value_abs), 0) as double)
        as industry_share_checked
    , cast(coalesce(sum(fair_value_abs) filter (where checked_by = 'label'), 0) / nullif(sum(fair_value_abs), 0) as double)
        as industry_share_checked_label
    , cast(coalesce(sum(fair_value_abs) filter (where checked_by = 'member_string'), 0) / nullif(sum(fair_value_abs), 0) as double)
        as industry_share_checked_member_string
    , cast(coalesce(sum(fair_value_abs) filter (where checked_by = 'member_rule'), 0) / nullif(sum(fair_value_abs), 0) as double)
        as industry_share_checked_member_rule
    , cast(coalesce(sum(fair_value_abs) filter (where has_text_sector), 0) / nullif(sum(fair_value_abs), 0) as double)
        as industry_share_text_sector
    , cast(coalesce(sum(fair_value_abs) filter (where has_company_sector), 0) / nullif(sum(fair_value_abs), 0) as double)
        as industry_share_company_sector
from flagged
group by 1, 2
