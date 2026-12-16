-- Owner ruling 2026-12-16: commitment lines are positions, and a commitment line is not a debt row that lacks its terms.
-- One row per position the PAGE marks as a commitment line: a heading printed above the position's row
-- (int_position_heading, any level) holds the text of var commitment_heading_pattern ("commitment", so also "commitments").
-- Read by the two "debt carries debt terms" checks (K1 in int_text_class_constraint, N6 in int_text_name_constraint),
-- which pass such a row when its fair value is not above zero. Nothing here changes a value, a class or what is
-- published.
--
-- Page layer only, on purpose: the text checks may not read anything after corrections or production
-- (pytests/test_text_models_no_production.py), so the two other marks of a commitment line are NOT used here:
--   the footnote status unfunded (int_position_status)       it is linked on positions after corrections, and slice F
--                                                            reads it with no independent check
--   membership through an other_schedule layout rule         block membership is decided after corrections
-- A fund that marks its commitment lines by footnote only is therefore not covered: those rows still fail K1 and N6.
--
-- NOT evidence: a fair value at or below zero on its own. A written-off loan has the same fair value (ruling 29a of
-- slice L); such a row with no terms and no commitments heading still fails.
--
-- evidence: the heading text matched (the nearest one when several levels match).
select accession, context_id
    , arg_min(text, heading_rank) as evidence
from {{ ref('int_position_heading') }}
where regexp_matches(lower(text), '{{ var("commitment_heading_pattern") }}')
group by accession, context_id
