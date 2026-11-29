-- Text slice L task L4 fix round 1 (item 4): a digit bracket (the shape of a footnote mark) INSIDE the page issuer or instrument text,
-- that is, one the trailing-mark rule left because text follows it ("Fund (2) Holdings LLC"). The rule removes only marks that end
-- the cell (or end the head before the cut separator); a bracket inside a name stays. Measured 2026-11-28 (q_l4f_marks_left.sql,
-- q_l4f_marks.sql): 0 in every fund; before the rule was made trailing-only, 286 cells of one fund held a mark before the separator
-- ("720 East CLO V Ltd (5)(7) - Class E"), now removed as the end of the head. Ceiling 0: a rise is a mark the rule cannot reach
-- or a name with a number in brackets, both worth reading.
{{ config(severity='error', warn_if='>0', error_if='>' ~ var('baseline_max')['int_page_name_cell_mark_inside_text']) }}
select accession, context_id, cik, report_date, issuer_text, instrument_text
from {{ ref('int_page_name_cell') }}
where regexp_matches(issuer_text, '\(\s*\d{1,3}\s*\)') or regexp_matches(instrument_text, '\(\s*\d{1,3}\s*\)')
