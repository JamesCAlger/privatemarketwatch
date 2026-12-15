-- Text slice L task L1 baseline (2026-11-27): contexts whose trailing number int_label does not take as a row number
-- because the page prints the same number at the end of a text cell of the label's printed row (a name such as
-- "Pikes Peak CLO 3"). Held beside the field (row_number_held), never dropped. Ceiling set to the measured count:
-- 7 contexts of one fund (4 distinct labels), baseline_max.int_label_row_number_page_held. A rise means another
-- name ends in a printed number; look at it. Detail: docs/baseline_text_label_2026-11-27.md.
-- Slice 6 S7 (2026-12-15): PINNED (macro pin_config): fails when the count differs from the recorded number in either direction; reason in var pin_reason.
{{ config(**pin_config(var('baseline_max')['int_label_row_number_page_held'])) }}
select accession, context_id, cik, report_date, label, row_number_held
from {{ ref('int_label') }}
where row_number_held is not null
