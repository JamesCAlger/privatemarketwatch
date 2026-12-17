-- Footnote statuses slice (spec section 2): macro commitment_status_basis on invented rows. Returns the cases that come out wrong.
--   c1 the note says nothing was drawn, fair value 0                        -> note_says_undrawn
--   c2 the same note, positive fair value and cost: the two disagree        -> marker_extent_not_shown (NOT partly drawn)
--   c3 printed under a commitments heading, negative fair value, no marker  -> commitment_heading
--   c4 under the heading, positive fair value, no marker                    -> null (the heading alone is not enough)
--   c5 marker, cost and fair value above zero                               -> marker_and_positive_value
--   c6 marker, negative cost and fair value (fees)                          -> marker_extent_not_shown
--   c7 marker, cost unknown                                                 -> marker_extent_not_shown
--   c8 FALSE POSITIVE: negative value, no marker, no heading                -> null
--   c9 marker, positive cost, fair value 0                                  -> marker_extent_not_shown
--   c10 marker, fair value null                                             -> marker_extent_not_shown
--   c11 under the heading, fair value null, no marker                       -> null
with cases as (
    select * from (values
          ('c1', true, false, true, 0.0, 0.0, 'note_says_undrawn')
        , ('c2', true, false, true, 5.0, 5.0, 'marker_extent_not_shown')
        , ('c3', false, true, false, null, -1.0, 'commitment_heading')
        , ('c4', false, true, false, 5.0, 5.0, null)
        , ('c5', false, false, true, 5.0, 5.0, 'marker_and_positive_value')
        , ('c6', false, false, true, -1.0, -1.0, 'marker_extent_not_shown')
        , ('c7', false, false, true, null, 5.0, 'marker_extent_not_shown')
        , ('c8', false, false, false, -1.0, -1.0, null)
        , ('c9', false, false, true, 5.0, 0.0, 'marker_extent_not_shown')
        , ('c10', false, false, true, 5.0, null, 'marker_extent_not_shown')
        , ('c11', false, true, false, 5.0, null, null)
    ) t(case_id, says_undrawn, under_heading, is_marked, cost, fair_value, expected)
)
select case_id, expected, got
from (
    select case_id, expected
        , {{ commitment_status_basis('says_undrawn', 'under_heading', 'is_marked', 'cost', 'fair_value') }} as got
    from cases
)
where got is distinct from expected
