-- Owner ruling 2026-12-16: macro commitment_line_passes on invented rows (applies, result, fair value not positive,
-- marked as a commitment line -> passes as a commitment line). Returns the cases that come out wrong.
--   a1 a failing debt row, fair value 0, marked                      -> true
--   a2 A REAL BREAK STILL FAILS: the same row with no mark           -> false (a written-off loan looks the same)
--   a3 A REAL BREAK STILL FAILS: marked, fair value above zero       -> false (a funded loan with no terms)
--   a4 FALSE POSITIVE: a passing row, marked                         -> false (nothing to change)
--   a5 FALSE POSITIVE: a constraint the rule does not cover          -> false
--   a6 a not_applicable row, marked                                  -> false
--   a7 unknown fair value (null), marked, failing                    -> false
with cases as (
    select * from (values
          ('a1', true, 'fail', true, 'k', true)
        , ('a2', true, 'fail', true, null, false)
        , ('a3', true, 'fail', false, 'k', false)
        , ('a4', true, 'pass', true, 'k', false)
        , ('a5', false, 'fail', true, 'k', false)
        , ('a6', true, 'not_applicable', true, 'k', false)
        , ('a7', true, 'fail', null, 'k', false)
    ) t(case_id, applies, result, fv_not_positive, commitment_key, expected)
)
select case_id, expected, got
from (
    select case_id, expected
        , {{ commitment_line_passes('applies', 'result', 'fv_not_positive', 'commitment_key') }} as got
    from cases
)
where got is distinct from expected
