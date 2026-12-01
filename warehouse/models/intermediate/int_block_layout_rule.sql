-- Totals slice T5 (2026-11-30): the per-filer layout rules as typed columns. One row per block_layout rule of a wrapper
-- copy (written by scripts/totals/layout_rules_to_wrappers.py from scripts/totals/layout_rules.json, loaded by the readings
-- loader, version 15, as stg_reading_rule rows whose parameter is canonical JSON). One row per rule: rule_id.
--
-- A layout rule decides which printed rows belong to a printed total's block. It never changes an amount. Layouts (the
-- loader's wrappers.py `_block_layout` checks their shape; int_block_open applies them):
--   unlabelled_open       an unlabelled total whose innermost kind is in kinds opens at the nearest heading of `level`
--                         (opens_at nearest_heading) or above the nearest position row with a printed first-column cell
--                         (first_column_row)
--   label_heading         a total whose label key is in label_keys opens at the heading whose key is heading_key
--                         (opens_at heading), at the schedule start (schedule_start) or holds no position of its own
--                         schedule (nothing)
--   affiliation_in_class  a total whose label key is in label_keys holds the positions above it whose heading at
--                         heading_level ends in ' - ' and an affiliation whose key is in affiliation_keys
--   other_schedule        a total whose label key is in label_keys also holds the positions of another schedule of the
--                         filing whose nearest heading's key is in heading_keys
--   line_member           the printed line whose label key is line_label_key is a member of the blocks whose label key
--                         is in label_keys, and no block itself
-- fitted_from: the fitted filings (scripts/totals/holdout_2026-11-30.csv) the rule was written from.
select
    rule_id
    , cik
    , json_extract_string(parameter, '$.layout') as layout
    , cast(json_extract(parameter, '$.kinds') as varchar[]) as kinds
    , json_extract_string(parameter, '$.opens_at') as opens_at
    , cast(json_extract(parameter, '$.level') as integer) as level
    , cast(json_extract(parameter, '$.label_keys') as varchar[]) as label_keys
    , json_extract_string(parameter, '$.heading_key') as heading_key
    , cast(json_extract(parameter, '$.heading_level') as integer) as heading_level
    , cast(json_extract(parameter, '$.affiliation_keys') as varchar[]) as affiliation_keys
    , cast(json_extract(parameter, '$.heading_keys') as varchar[]) as heading_keys
    , json_extract_string(parameter, '$.line_label_key') as line_label_key
    , cast(json_extract(parameter, '$.fitted_from') as varchar[]) as fitted_from
    , nullif(json_extract_string(parameter, '$.note'), '') as note
    , valid_from
    , valid_to
    , evidence
from {{ ref('stg_reading_rule') }}
where action = 'block_layout'
