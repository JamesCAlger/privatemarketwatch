-- Slice I task I6: the industry corrections held for the owner (no_op held_for_owner) and the reproduced ones, by fund, typed value,
-- printed heading, how the rule reads it (heading_reading, not_industry_kind), whether the value equals the heading by page key
-- (value_vs_heading) and the read's industry_text, with the quarters. Read only.
select cik, outcome_key, value_typed, heading_text_printed, heading_reading, not_industry_kind, value_vs_heading, value_before as industry_text
    , count(*) as corrections, min(report_date) as first_quarter, max(report_date) as last_quarter
from int_correction_industry
group by all
order by outcome_key, cik, corrections desc, value_typed
