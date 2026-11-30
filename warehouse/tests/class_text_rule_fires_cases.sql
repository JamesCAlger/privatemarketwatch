-- Text slice C task C3: cases for macro class_text_rule_fires (the one definition of when a conditional class_text rule fires) and
-- class_text_rule_in_force, on invented rules. Returns each case whose result is not the expected one; ceiling 0, error.
-- FALSE POSITIVES: a rule conditional on the structured categories does not fire under an equity or a debt heading, nor where no
-- heading gives a category (null); a rule outside its dates is not in force.
with r as (
    select * from (values
        ('cond', ['structured_debt', 'structured_equity', 'structured_unspecified']::varchar[], null::date, null::date),
        ('uncond', null::varchar[], null::date, null::date),
        ('dated', null::varchar[], date '2024-03-31', date '2024-12-31')
    ) t(rule_id, under_category, valid_from, valid_to)
)

, cases as (
    select * from (values
        ('cond', 'structured_debt', date '2025-03-31', true),
        ('cond', 'structured_unspecified', date '2025-03-31', true),
        ('cond', 'equity_unspecified', date '2025-03-31', false),
        ('cond', 'debt_unspecified', date '2025-03-31', false),
        ('cond', null, date '2025-03-31', false),
        ('uncond', null, date '2025-03-31', true),
        ('uncond', 'equity_unspecified', date '2025-03-31', true),
        ('dated', null, date '2024-06-30', true),
        ('dated', null, date '2025-03-31', false),
        ('dated', null, date '2023-12-31', false)
    ) t(rule_id, heading_category, report_date, expected)
)

, evaluated as (
    select c.*
        , ({{ class_text_rule_fires('r', 'c.heading_category') }} and {{ class_text_rule_in_force('r', 'c.report_date') }}) as result
    from cases c
    join r using (rule_id)
)

select * from evaluated where result is distinct from expected
