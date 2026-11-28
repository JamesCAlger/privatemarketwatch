-- Text slice L final fix wave (2026-11-28, rulings 29a and 29b): the N6 decision (macros name_n6_result, name_n6_reason) and N3's instrument
-- check (macro name_instrument_in_row) on invented rows. Returns every row whose verdict is not the expected one. Ceiling 0.
-- N6 (has_debt_word, has_fact, has_nonzero_fact, fair_value_not_positive -> result):
--   a1 no debt word                                   -> not_applicable
--   a2 debt word, no fact                             -> fail (no principal, rate or spread)
--   a3 debt word, a non-zero fact                     -> pass
--   a4 debt word, only zero facts, fair value <= 0    -> fail (ruling 29a: listed with the possibly unfunded rows, no longer a pass)
--   a5 FALSE POSITIVE: only zero facts, fair value above zero -> pass (a zero still counts as present there)
--   a6 FALSE POSITIVE: a non-zero fact and fair value <= 0     -> pass (the fair value alone does not fail a row with a real fact)
-- N3 instrument (origin, instrument, cell -> found):
--   b1 column, the cell is the instrument (spaces around)  -> found
--   b2 column, the cell only CONTAINS the instrument        -> not found (ruling 29b: equality for an instrument from its own column)
--   b3 cut, the issuer cell contains the cut tail           -> found (true by construction for a cut)
--   b4 FALSE POSITIVE: cut, the text is in no cell          -> not found
--   b5 column, the cell has a trailing footnote mark and a doubled space -> found (the cell is taken as the page rule takes it, name_norm)
with n6 as (
    select * from (values
        ('a1', false, true, true, false, 'not_applicable'),
        ('a2', true, false, false, false, 'fail'),
        ('a3', true, true, true, false, 'pass'),
        ('a4', true, true, false, true, 'fail'),
        ('a5', true, true, false, false, 'pass'),
        ('a6', true, true, true, true, 'pass')
    ) t(case_id, has_debt_word, has_fact, has_nonzero_fact, fv_not_positive, expected)
)

, n6_got as (
    select *
        , {{ name_n6_result('has_debt_word', 'has_fact', 'has_nonzero_fact', 'fv_not_positive') }} as got
        , {{ name_n6_reason('has_debt_word', 'has_fact', 'has_nonzero_fact', 'fv_not_positive') }} as got_reason
    from n6
)

, n3 as (
    select * from (values
        ('b1', 'column', 'First lien term loan', ' First lien term loan ', true),
        ('b2', 'column', 'Term loan', 'First lien term loan', false),
        ('b3', 'cut', 'Class A Units', 'Acme Holdings LLC - Class A Units', true),
        ('b4', 'cut', 'Class B Units', 'Acme Holdings LLC - Class A Units', false),
        ('b5', 'column', 'Term loan', 'Term  loan (2)', true)
    ) t(case_id, origin, instrument, cell_text, expected)
)

, n3_got as (
    select *, {{ name_instrument_in_row('origin', 'instrument', 'cell_text') }} as got from n3
)

select case_id, 'N6' as check_name, got, expected
from n6_got
where got is distinct from expected
   or (got = 'fail') is distinct from (got_reason is not null)
union all
select case_id, 'N3 instrument', cast(got as varchar), cast(expected as varchar)
from n3_got
where got is distinct from expected
