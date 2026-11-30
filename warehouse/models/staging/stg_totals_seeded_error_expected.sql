-- Totals slice T7 (2026-11-30): the expected result of every block a seeded case affects
-- (scripts/totals/seeded_errors_expected_2026-11-30.csv, var totals_seeded_error_expected_file), written before the
-- trial was run. Types only, no logic: hints split on '|' and sorted, empty for none (a block that ties carries none).
{{ config(materialized='table') }}
select
    trim(case_id) as case_id
    , trim(block_context_id) as block_context_id
    , trim(expected_status) as expected_status
    , cast(expected_difference_units as double) as expected_difference_units
    , case when nullif(trim(expected_hints), '') is not null
        then list_sort(string_split(trim(expected_hints), '|')) end as expected_hints
    , note
from {{ source('totals', 'seeded_error_expected') }}
