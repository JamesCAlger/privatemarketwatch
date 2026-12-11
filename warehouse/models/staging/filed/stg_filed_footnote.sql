-- Thin view over the filed-layer table footnote: columns by name, no logic.
select
    accession
    , footnote_id
    , text
    , text_length
    , text_sha256
    , footnote_index
    , prev_table_index
    , prefix_text
    , prefix_length
    , in_table
from {{ source('filed', 'footnote') }}
