-- Text slice I task I6 (2026-12-07): no industry correction changes an industry. Owner answer 5 (2026-12-02): a correction that differs
-- from the printed industry is listed with both values and applied to nothing until the owner reads the list; one that agrees is
-- reproduced (the read stands). So industry_text and industry_filled after corrections equal the read's on every published position,
-- and no correction outcome is applied. Ceiling 0.
-- MUST BE RELAXED WHEN THE OWNER RELEASES CORRECTIONS: then the rows whose correction outcome is applied differ by design; keep the test
-- for every other row (where correction_outcome is distinct from 'applied').
-- (Task I9, from the I8 review.) Relaxing this test is not enough. Three readers take the fill source and the route from
-- int_industry_read (the read before corrections), which is right only while no correction is applied; each must be re-pointed
-- to the corrected industry when the first correction is applied:
--   fact_observation.wh_industry_fill_source and fact_observation.wh_industry_checked_by (models/marts/fact_observation.sql);
--   the route CTE of int_industry_fund_period_share (the checked_by route per position).
select accession, context_id, industry_text, industry_text_read, industry_filled, industry_filled_read, correction_id, correction_outcome
from {{ ref('int_industry_corrected') }}
where industry_text is distinct from industry_text_read
   or industry_filled is distinct from industry_filled_read
   or correction_outcome = 'applied'
