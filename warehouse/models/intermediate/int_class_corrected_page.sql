-- Text slice C task C4 (2026-11-29): the class read of the positions a correction made published that the read side has no row for
-- (the after-corrections entry point; the pattern and reasons of task L11 part B). One row per (accession, context_id, field), with
-- the columns of int_text_class_read (macro class_text_read: the same definition, not a copy).
-- Positions: int_name_corrected_page_cell (published after corrections, no row in int_page_name_cell; 60 on 2026-11-29). Inputs:
--   cell     the instrument text the page read of their printed row gives (int_name_corrected_page_cell.instrument_text)
--   heading  NONE. int_position_heading has positions of int_page_position only, so no heading is read for these positions (the page
--            read after corrections has no heading columns either). Measured 2026-11-29: the 60 belong to two funds that print the
--            class in the cell; those funds' heading rules state an issuer kind (one fund) or nothing (the other). Reading their
--            headings needs int_position_heading's logic as a macro over these positions: more than the L11 pattern, not built
--            (task C4 report, options)
--   label    the label's instrument part (int_label_part)
--   cash     int_row_corrected.is_cash
-- This model sits AFTER the corrections (it reads int_row_corrected); the read has no path to it. Held values of these positions stay in
-- the held column; int_text_class_held and int_text_class_finding are the read side's. Agreement is consistency, not correctness.
with pos as (
    select c.accession, c.context_id, c.cik, c.report_date, r.is_published, r.is_cash
    from {{ ref('int_name_corrected_page_cell') }} c
    join {{ ref('int_row_corrected') }} r on r.accession = c.accession and r.context_id = c.context_id
)

, cell as (
    select accession, context_id, instrument_text as text from {{ ref('int_name_corrected_page_cell') }}
)

, heading as (
    select null::varchar as accession, null::varchar as context_id, null::bigint as heading_rank, null::integer as distance_rows
        , null::varchar as text
    where false
)

, label as (
    select accession, context_id, text from {{ ref('int_label_part') }} where part = 'instrument_text'
)

select * from {{ class_text_read('pos', 'cell', 'heading', 'label') }}
