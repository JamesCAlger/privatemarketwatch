-- Text slice I task I8: fact_fund_period's industry shares are int_industry_fund_period_share's, on int_row_coverage's basis.
-- Error, ceiling 0. The shares themselves are recounted against int_row_coverage by tests/int_industry_fund_period_share_reconciles.sql
-- (it also runs in the CI fixture, where the marts are not built). Fails, on every fund-period of the mart, where
--   a share of the mart differs from the model's (null-safe; a mart row with no model row must have null shares);
--   industry_share_checked is above coverage_share_in_tied_block by more than 1e-9 (a checked position sits in a tied block);
--   (task I9, from the I8 review) coverage_share_in_tied_block is not null and industry_share_printed is null, or the reverse: a
--   fund-period with positions must have both, so a missing share row cannot pass (0 rows on the I9 build).
-- A fund-period of the model that is not in the mart's grain (2026-09-30 of three funds on the 2026-12-07 build: production has
-- not built the quarter and the financials file does not hold it) is listed by tests/baseline_fact_fund_period_industry_shares_outside.sql.
select f.cik, f.report_date
    , case when f.industry_share_checked > f.coverage_share_in_tied_block + 1e-9 then 'checked share above tied-block share'
           when (f.coverage_share_in_tied_block is null) <> (f.industry_share_printed is null)
               then 'coverage share and printed share not both present or both null'
           else 'share differs from int_industry_fund_period_share' end as problem
    , f.industry_share_checked, f.coverage_share_in_tied_block, s.industry_share_checked as model_share_checked
from {{ ref('fact_fund_period') }} f
left join {{ ref('int_industry_fund_period_share') }} s on s.cik = f.cik and s.report_date = f.report_date
where f.industry_share_printed is distinct from s.industry_share_printed
   or f.industry_share_filled is distinct from s.industry_share_filled
   or f.industry_share_checked is distinct from s.industry_share_checked
   or f.industry_share_checked_label is distinct from s.industry_share_checked_label
   or f.industry_share_checked_member_string is distinct from s.industry_share_checked_member_string
   or f.industry_share_checked_member_rule is distinct from s.industry_share_checked_member_rule
   or f.industry_share_text_sector is distinct from s.industry_share_text_sector
   or f.industry_share_company_sector is distinct from s.industry_share_company_sector
   or f.industry_share_checked > f.coverage_share_in_tied_block + 1e-9
   or (f.coverage_share_in_tied_block is null) <> (f.industry_share_printed is null)
