-- Text slice I task I6 (2026-12-07): no industry correction changes an industry. Owner answer 5 (2026-12-02): a correction that differs
-- from the printed industry is listed with both values and applied to nothing until the owner reads the list; one that agrees is
-- reproduced (the read stands). So industry_text and industry_filled after corrections equal the read's on every published position,
-- and no correction outcome is applied. Ceiling 0.
-- MUST BE RELAXED WHEN THE OWNER RELEASES CORRECTIONS: then the rows whose correction outcome is applied differ by design; keep the test
-- for every other row (where correction_outcome is distinct from 'applied').
select accession, context_id, industry_text, industry_text_read, industry_filled, industry_filled_read, correction_id, correction_outcome
from {{ ref('int_industry_corrected') }}
where industry_text is distinct from industry_text_read
   or industry_filled is distinct from industry_filled_read
   or correction_outcome = 'applied'
