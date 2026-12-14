-- Slice 6 S4a (2026-12-14; docs/s4_reasons_design.md B.6, owner approval 2026-12-14 in docs/2026-12-11-slice-6-plan.md): the spread of a
-- PIK-only position read as a coupon, where the page prints no reference rate, is ABSENT, not unresolved: a fixed PIK coupon has no
-- margin. A status change, not a value (the spread stays empty). A reading rule, no owner signature key (as int_spread_printed_total):
-- the fund declares the coupon reading (pik_only_is_coupon, whose action_field row already says the PIK tag is not a margin on such a
-- row), and the condition rests on no class judgement, so it is not gated by class_value_rule_signed. int_field_classed applies it.
-- One row per published position (int_row_corrected is_published) where all of these hold:
--   - the corrected spread row is unresolved with reason text_not_read and no spread was filed (no spread tag);
--   - the corrected interest_rate row is unresolved with reason text_not_read, and neither a rate tag nor a cash-pay tag was filed (the
--     PIK tag is the only rate tag; the same withheld reading as condition pik_only_coupon of int_class_value_candidate);
--   - the corrected PIK rate is above zero (a correction may supply it);
--   - the fund declares pik_only_is_coupon on the report date (stg_reading_rule);
--   - int_text_rate_read reports the reference rate as not_printed. A position with no read row, a code printed and not decided
--     (code_undecided), a conflict, or a reference rate read is NOT here: a printed reference rate is the margin reading's ground (R2b).
-- The class is not tested: the spread has no margin whatever the instrument (the R2a, R3a, R3b and R2a_unsure_basis positions alike).
--   reading_rule_id  the fund's pik_only_is_coupon rule (the lowest id where two are in force; a test keeps it to one)
--   pik_rate         the corrected PIK rate, kept for the reader of this listing
-- Corrected side (reads int_field_corrected); nothing here reads production's values, ids or files.
with published as (
    select accession, context_id from {{ ref('int_row_corrected') }} where is_published
)

, val as (
    select
        f.accession
        , f.context_id
        , any_value(f.cik) as cik
        , any_value(f.report_date) as report_date
        , any_value(f.status) filter (where f.field = 'spread') as spread_row_status
        , any_value(f.reason) filter (where f.field = 'spread') as spread_row_reason
        , any_value(f.value_filed) filter (where f.field = 'spread') as spread_filed
        , any_value(f.status) filter (where f.field = 'interest_rate') as rate_row_status
        , any_value(f.reason) filter (where f.field = 'interest_rate') as rate_row_reason
        , any_value(f.value_filed) filter (where f.field = 'interest_rate') as rate_filed
        , any_value(f.value_filed) filter (where f.field = 'interest_rate_cash') as cash_filed
        , any_value(f.value) filter (where f.field = 'pik_rate') as pik_rate
    from {{ ref('int_field_corrected') }} f
    semi join published p on p.accession = f.accession and p.context_id = f.context_id
    where f.field in ('spread', 'interest_rate', 'interest_rate_cash', 'pik_rate')
    group by 1, 2
)

, reading as (
    select cik, rule_id, valid_from, valid_to
    from {{ ref('stg_reading_rule') }}
    where action = 'pik_only_is_coupon'
)

, scope as (
    select v.accession, v.context_id, v.cik, v.report_date, v.pik_rate, min(g.rule_id) as reading_rule_id
    from val v
    join reading g
        on g.cik = v.cik
        and (g.valid_from is null or g.valid_from <= v.report_date) and (g.valid_to is null or g.valid_to >= v.report_date)
    where v.spread_row_status = 'unresolved' and v.spread_row_reason = 'text_not_read' and v.spread_filed is null
      and v.rate_row_status = 'unresolved' and v.rate_row_reason = 'text_not_read' and v.rate_filed is null and v.cash_filed is null
      and v.pik_rate > 0
    group by all
)

, no_reference as (
    select accession, context_id from {{ ref('int_text_rate_read') }} where reference_rate_status = 'not_printed'
)

select
    s.accession
    , s.context_id
    , s.cik
    , s.report_date
    , s.pik_rate
    , 'pik_only_no_margin' as reason
    , s.reading_rule_id
from scope s
semi join no_reference r on r.accession = s.accession and r.context_id = s.context_id
