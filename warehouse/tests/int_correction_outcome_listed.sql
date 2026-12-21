-- Slice 5 Task 3: every outcome and reason of int_correction_application is one of the closed list (the five outcomes,
-- each with its own reasons; applied has none). A new pair fails the build until it is written here and given a
-- ceiling in var correction_outcome_max.
-- Slice 5 Task 4: deferred rate_reading_not_rerun is gone (every rate correction now has a real outcome); added
-- failed value_not_known (a kind other than all_in or cash), legs_do_not_add, pik_above_rate, kind_not_decidable and
-- rate_reading_unresolved (int_rate_corrected row_failure).
-- Text slice I task I6: added no_op held_for_owner (an industry correction the printed industry does not reproduce: owner answer 5,
-- listed with both values and applied to nothing until the owner reads the list).
-- PR 42 review fix 2 (2026-12-18): added rejected rate_replacement_incomplete (ceiling 0; no warehouse rate correction exists today).
-- Part 2 Task 3 (notes item 9): added rejected b2_rate_replacement_incomplete (the B2 store's own all-or-nothing rule; named, ceiling 0).
with listed as (
    select * from (values
        ('applied', ''),
        ('no_op', 'evidence_only'), ('no_op', 'procedure_not_built'), ('no_op', 'equal_to_normalised'),
        ('no_op', 'already_absent'),
        ('rejected', 'target_not_found'), ('rejected', 'target_not_position'),
        ('rejected', 'conflict'), ('rejected', 'expected_value_differs'), ('rejected', 'printed_cell_not_found'),
        ('rejected', 'printed_cell_not_dash_or_zero'),
        ('failed', 'value_not_numeric'), ('failed', 'value_not_date'), ('failed', 'value_not_known'),
        ('failed', 'unit_not_known'), ('failed', 'no_fx_rate'), ('failed', 'conversion_unresolved'),
        ('failed', 'legs_do_not_add'), ('failed', 'pik_above_rate'), ('failed', 'kind_not_decidable'),
        ('failed', 'rate_reading_unresolved'),
        ('deferred', 'field_not_held'), ('deferred', 'no_companion_column'),
        -- text slice L task L8: a name correction against the name read (int_correction_name)
        ('no_op', 'reproduced_by_read'), ('applied', 'instrument_withheld'),
        ('applied', 'page_rule_gives_no_instrument'), ('applied', 'label_text_over_page'), ('rejected', 'value_is_only_a_mark'),
        -- text slice C task C10: a class correction against the roll-up of the class read (int_correction_class)
        ('applied', 'rollup_undecided'), ('applied', 'read_has_no_value'), ('applied', 'class_basis_label_only'),
        ('applied', 'class_basis_unsure_rule'), ('no_op', 'target_not_published'),
        -- text slice I task I6: an industry correction the printed industry does not reproduce, held for the owner (owner answer 5)
        ('no_op', 'held_for_owner'),
        -- owner rulings 2026-12-09: an industry correction whose value is a text the fund's rules list as not an industry
        ('no_op', 'value_not_an_industry'),
        -- PR 42 review fix 2 (2026-12-18): the other half of a new (warehouse) rate and kind pair on one row failed the screen
        ('rejected', 'rate_replacement_incomplete'),
        ('rejected', 'b2_rate_replacement_incomplete')
    ) t(outcome, reason)
)

select a.outcome, a.reason, count(*) as targets
from {{ ref('int_correction_application') }} a
anti join listed l on l.outcome = a.outcome and l.reason = coalesce(a.reason, '')
group by 1, 2
