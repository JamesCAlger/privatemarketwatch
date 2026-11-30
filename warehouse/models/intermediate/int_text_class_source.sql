-- Text slice C task C4 (2026-11-29): what each page source and the label state about the class of each published position, read
-- apart (macro class_text_sources, the one definition of the class read). One row per (accession, context_id, source, field) stated:
--   source  cell     the page instrument text through the fund's instrument_text rules (a conditional rule is evaluated against
--                    the category the heading source gives)
--           heading  the NEAREST heading above the position that states the field (fields one by one); heading_distance is its
--                    distance in document rows (int_position_heading.distance_rows), heading_rank its rank (1 = nearest).
--                    Farther class headings are not rows here: where they state a different value they are held
--                    (int_text_class_held, heading_conflict)
--           label    the label's instrument part through the same instrument_text rules: a check only, never a value
-- field: category, lien, instrument_type, issuer_kind. value: a value of seeds class_category, class_lien, class_type, or fund_vehicle.
-- rule_id: the class_text rule that stated it. The cash flag is not a text source: int_text_class_read applies it.
-- Positions: published before corrections (the read side; no path to corrections or production). Agreement between sources is
-- consistency between texts the same filer typed, not correctness.
with {{ class_read_side_inputs() }}

select accession, context_id, cik, report_date, source, field, value, rule_id, heading_distance, heading_rank
from {{ class_text_sources('pos', 'cell', 'heading', 'label') }}
where is_lead
