-- Decides the precision of each position's maturity date after corrections (slice 6 S1, 2026-12-14; design note
-- docs/s1_maturity_design.md section 2.7). One row per (accession, context_id) of int_field_corrected's maturity_date
-- rows that hold a date. The chain carries value_date only; this small model gives the precision beside it, so that the
-- mart (S2) unions it as field maturity_precision with no logic of its own.
--
-- precision, the first that applies:
--   the corrected maturity was set by a correction (correction_id not null)       day: production's correction stores
--                                                                                  write YYYY-MM-DD
--   the corrected maturity is the page's (rule_id the page rule of
--   int_text_maturity_read, which gave this date)                                  the page's: month (an m/yyyy cell,
--                                                                                  stored as the month's last day) or day
--   else (a tagged date, rule gd_maturity_date)                                    day: an ISO date
-- source says which of the three: correction, printed_page, tag.
-- rule_id, correction_id (slice 6 S2 follow-up, 2026-12-14, new columns): those of the int_field_corrected maturity_date row the
-- precision is decided from, as that row holds them (the page rule, the tag rule, or the correction that set the date).
-- Positions with no maturity date have no row. Production's maturity_precision is not compared (cmp_rate header): its
-- page dates carry 'unknown'.
with corrected as (
    select accession, context_id, cik, report_date, value_date, rule_id, correction_id
    from {{ ref('int_field_corrected') }}
    where field = 'maturity_date' and value_date is not null
)

, page as (
    select accession, context_id, rule_id, value_date, precision
    from {{ ref('int_text_maturity_read') }}
    where status = 'read'
)

select
    c.accession
    , c.context_id
    , c.cik
    , c.report_date
    , c.value_date
    , case
        when c.correction_id is not null then 'correction'
        when p.rule_id is not null then 'printed_page'
        else 'tag'
      end as source
    , case
        when c.correction_id is not null then 'day'
        when p.rule_id is not null then p.precision
        else 'day'
      end as precision
    , c.rule_id
    , c.correction_id
from corrected c
left join page p
    on p.accession = c.accession and p.context_id = c.context_id and p.rule_id = c.rule_id and p.value_date = c.value_date
