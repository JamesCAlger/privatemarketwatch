-- Totals slice T7 (2026-11-30): the seeded errors, one row per case (scripts/totals/seeded_errors_2026-11-30.csv, var
-- totals_seeded_error_file). Types only, no logic. A table, so the CSV is read once at build time (its path is relative
-- to warehouse/).
--   kind     drop (the member leaves the block), duplicate (the member is counted twice in the block), change (the
--            position's counted fair value becomes value * factor + delta, so every block holding it sees it), move
--            (the member leaves the block and joins the target block)
--   factor   change only; 1 when empty
--   delta    change only, in dollars; 0 when empty
{{ config(materialized='table') }}
select
    trim(case_id) as case_id
    , trim(cik) as cik
    , trim(accession) as accession
    , trim(kind) as kind
    , trim(block_context_id) as block_context_id
    , trim(block_key) as block_key
    , trim(member_context_id) as member_context_id
    , nullif(trim(target_context_id), '') as target_context_id
    , nullif(trim(target_block_key), '') as target_block_key
    , cast(coalesce(nullif(trim(factor), ''), '1') as decimal(38, 10)) as factor
    , cast(coalesce(nullif(trim(delta), ''), '0') as decimal(38, 10)) as delta
    , note
from {{ source('totals', 'seeded_error') }}
