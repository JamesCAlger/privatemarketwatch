-- T7: the seeded trial, one row per (case, block): kind, block context, expected and actual status, difference in
-- printing units and hints, the hint rows, case_resolved, in_expected, as_expected. Read-only. Run from warehouse/.
select case_id, kind, block_context_id, row_index, level, case_resolved, in_expected
    , expected_status, actual_status, expected_difference_units, actual_difference_units
    , array_to_string(expected_hints, '|') as expected_hints, array_to_string(actual_hints, '|') as actual_hints
    , as_expected, array_to_string(actual_hint_rows, '; ') as hint_rows
from int_block_seeded_trial
order by case_id, row_index
