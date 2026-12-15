-- Slice 6 S4a (2026-12-14; docs/s4_reasons_design.md Part A, owner approval 2026-12-14 in docs/2026-12-11-slice-6-plan.md): the spread of
-- a position tagged with both a spread and a PIK rate, in a fund that declares the reading printed_margin_cash_plus_pik. A READING rule:
-- the fund's wrapper declares the reading and the owner defined spread as the total margin (2026-11-27); no owner signature key, so it is
-- not a row of seed class_value_rule and not gated by class_value_rule_signed. int_field_classed applies the decided rows.
-- One row per published position (int_row_corrected is_published) whose corrected spread row is unresolved with reason text_not_read
-- (int_field_rule cannot decide the action: it needs the printed total, which int_text_rate_read reads after int_field_normalised, so
-- deciding it there would be a cycle), with a spread tag above zero and a corrected PIK rate above zero, in a fund that declares
-- printed_margin_cash_plus_pik on the report date (stg_reading_rule, the wrapper copies).
--   t_spread       T, the spread tag in percent: value_normalised where the corrected row holds one, else value_filed x 100 (the
--                  fraction_to_percent scale of gd_spread_pure, the default for a spread tagged as a pure number; the unit is not
--                  checked here: a tag filed in percent gives a T 100 times too large, which no printed total equals, so the row
--                  stays unresolved, printed_total_differs)
--   pik_rate       P, the corrected PIK rate (a correction may supply it)
--   printed_total  M, int_text_rate_read.spread: the total margin the page prints, as the printed-rate read holds it
--   spread_status  int_text_rate_read.spread_status (null where the position has no read row)
--   decision, reason, value: the first that holds (tolerance var text_legs_tolerance, 0.011, production's _MARGIN_TOL):
--     0. the position's class is not in the debt family (seed class_category over int_class_position.category; no class read is
--        not debt either): unresolved, not_debt
--     1. spread_status constraint_cash_margin_negative (the reader held the cash part as negative: the printed margin is below the PIK
--        part): unresolved, pik_above_printed_total (design note B.3 rank 33)
--     2. spread_status not sum_of_legs (the page has not stated both parts of the margin; a cash_leg_only read could be the cash part
--        alone): unresolved, printed_total_not_read
--     3. P > M + tol: unresolved, pik_above_printed_total
--     4. |M - (T + P)| <= tol and |M - T| > tol: tag_spread_plus_pik, printed_total_equals_tag_plus_pik, value T + P
--     5. |M - T| <= tol: tag_spread, printed_total_equals_tag, value T (owner approval: T is published where the page confirms it)
--     6. otherwise: unresolved, printed_total_differs
--   value is always T or T + P exactly (test int_spread_printed_total_value_is_a_tag): the page chooses between the two tagged numbers,
--   it never supplies a number of its own. Nothing else is set: not interest_rate, pik_rate or the legs.
--   reading_rule_id  the fund's printed_margin_cash_plus_pik rule (the lowest id where two are in force; a test keeps it to one)
--   text_rule_id     int_text_rate_read.spread_rule_id, the text rules that read the printed total
-- Corrected side (reads int_field_corrected and int_class_position); nothing here reads production's values, ids or files.
{% set tol = var('text_legs_tolerance') %}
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
        , any_value(coalesce(f.value_normalised, f.value_filed * 100)) filter (where f.field = 'spread') as t_spread
        , any_value(f.value) filter (where f.field = 'pik_rate') as pik_rate
    from {{ ref('int_field_corrected') }} f
    semi join published p on p.accession = f.accession and p.context_id = f.context_id
    where f.field in ('spread', 'pik_rate')
    group by 1, 2
)

, reading as (
    select cik, rule_id, valid_from, valid_to
    from {{ ref('stg_reading_rule') }}
    where action = 'printed_margin_cash_plus_pik'
)

, scope as (
    select v.*, min(g.rule_id) as reading_rule_id
    from val v
    join reading g
        on g.cik = v.cik
        and (g.valid_from is null or g.valid_from <= v.report_date) and (g.valid_to is null or g.valid_to >= v.report_date)
    where v.spread_row_status = 'unresolved' and v.spread_row_reason = 'text_not_read' and v.t_spread > 0 and v.pik_rate > 0
    group by all
)

, family as (
    select p.accession, p.context_id, c.family
    from {{ ref('int_class_position') }} p
    join {{ ref('class_category') }} c on c.value = p.category
)

, fact as (
    select
        s.accession, s.context_id, s.cik, s.report_date, s.t_spread, s.pik_rate
        , r.spread as printed_total
        , r.spread_status
        , r.spread_rule_id as text_rule_id
        , s.reading_rule_id
        , coalesce(f.family = 'debt', false) as is_debt
    from scope s
    left join family f on f.accession = s.accession and f.context_id = s.context_id
    left join {{ ref('int_text_rate_read') }} r on r.accession = s.accession and r.context_id = s.context_id
)

, decided as (
    select
        *
        , case
            when not is_debt then 'not_debt'
            when spread_status = 'constraint_cash_margin_negative' then 'pik_above_printed_total'
            when spread_status is distinct from 'sum_of_legs' or printed_total is null then 'printed_total_not_read'
            when pik_rate > printed_total + {{ tol }} then 'pik_above_printed_total'
            when abs(printed_total - (t_spread + pik_rate)) <= {{ tol }} and abs(printed_total - t_spread) > {{ tol }}
                then 'printed_total_equals_tag_plus_pik'
            when abs(printed_total - t_spread) <= {{ tol }} then 'printed_total_equals_tag'
            else 'printed_total_differs'
          end as reason
    from fact
)

select
    accession
    , context_id
    , cik
    , report_date
    , t_spread
    , pik_rate
    , printed_total
    , spread_status
    , case reason
        when 'printed_total_equals_tag_plus_pik' then 'tag_spread_plus_pik'
        when 'printed_total_equals_tag' then 'tag_spread'
        else 'unresolved'
      end as decision
    , case reason
        when 'printed_total_equals_tag_plus_pik' then t_spread + pik_rate
        when 'printed_total_equals_tag' then t_spread
      end as value
    , reason
    , reading_rule_id
    , text_rule_id
from decided
