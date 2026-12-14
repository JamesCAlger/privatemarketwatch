-- Text slice L task L4 fix round 1 (item 3): cuts of the issuer cell that the rule refuses (instrument_cut refused), against a
-- ceiling. Measured 2026-11-28 (q_l4_counts.sql, q_l4f_refused.sql): 59 positions. one fund 37 no_instrument_word (all "Cadence -
-- Southwick, Inc.", a company name printed with a dash; the first version's guard refused the same 37), another fund 22 tail_is_name (two
-- cells whose separator sits inside a bracket, "GSO DL Co-Invest EIS LP (EIS Acquisition Holdings, LP - Class A Common Units)", 11
-- positions each). Every refused cell keeps the text after the separator in cell_instrument_tail. The ceiling is the measured
-- count: a rise is a new cell shape the instrument-word list or the name pattern did not expect (an instrument with none of the
-- words, or a company name that matches); look at q_l4f_refused.sql. A fall is a fixed cell. Warns while above 0.
-- L11 A1 (2026-11-29): the bracket guard cuts two cells of one fund (22 positions) and moves the closing bracket back to the issuer, so the
-- ceiling is 37 (the "Cadence - Southwick, Inc." cell of the other fund, no instrument word).
-- Slice 6 S7 (2026-12-15): PINNED (macro pin_config): fails when the count differs from the recorded number in either direction; reason in var pin_reason.
{{ config(**pin_config(var('baseline_max')['int_page_name_cell_cut_refused'])) }}
select accession, context_id, cik, report_date, cut_refusal, issuer_text as whole_cell, cell_instrument_tail
from {{ ref('int_page_name_cell') }}
where instrument_cut = 'refused'
