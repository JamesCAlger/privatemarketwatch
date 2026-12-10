-- Text slice F task F2a: the frozen cases of macro footnote_family. Returns the cases that fail.
--   pin     the family of text_a is exactly `expected`
--   same    text_a and text_b are one family (they differ by a date, an amount, the printed number or white space)
--   differ  text_a and text_b are two families (the function must split: a merged pair would be a silent error)
with cases as (
    select * from (values
        ('pin', 'Loan was on non-accrual status as of June 30, 2026.', null, 'loan was on non-accrual status as of M # #'),
        ('pin', '(6) The investment is not a qualifying asset under Section 55(a) of the 1940 Act; 25.8% of total assets.', null,
            'the investment is not a qualifying asset under section #(a) of the # act; #% of total assets.'),
        ('same', 'Loan was on non-accrual status as of June 30, 2026.', '(32)Loan was on non-accrual status as of December 31, 2024.', null),
        ('same', 'The interest rate floor on these investments as of March 31, 2025 was 0.75%.',
            'The interest rate floor on these  investments as of September 30, 2026 was 1.00%.', null),
        ('same', '( 7 )  Investment is non-income producing.', 'Investment is non-income producing.', null),
        ('differ', 'Loan was on non-accrual status as of June 30, 2026.', 'Loan was not on non-accrual status as of June 30, 2026.', null),
        ('differ', 'This portfolio company is a qualifying asset.', 'This portfolio company is not a qualifying asset.', null),
        ('differ', 'Security may be deemed a restricted security under the Securities Act.',
            'Security is subject to contractual restrictions on sales.', null),
        ('differ', 'The Company owns five percent or more of the voting securities.',
            'The Company owns twenty-five percent or more of the voting securities.', null),
        ('differ', 'Position is an unfunded commitment.', 'Position or portion thereof is an unfunded commitment.', null),
        ('differ', 'Loan was on non-accrual status as of June 30, 2026.', 'Investment was on non-accrual status as of June 30, 2026.', null)
    ) t(kind, text_a, text_b, expected)
)

, done as (
    select *, {{ footnote_family('text_a') }} as family_a, {{ footnote_family('text_b') }} as family_b from cases
)

select * from done
where (kind = 'pin' and family_a is distinct from expected)
   or (kind = 'same' and family_a is distinct from family_b)
   or (kind = 'differ' and family_a is not distinct from family_b)
