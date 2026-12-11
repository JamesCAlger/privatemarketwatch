-- Thin view over the filed-layer table text_block (parser version 4): columns by name, no logic.
select
    accession
    , block_index
    , prev_table_index
    , text
    , text_length
    , text_sha256
    , footnote_ids
    , has_inner_blocks
from {{ source('filed', 'text_block') }}
