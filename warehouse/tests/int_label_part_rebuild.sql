-- Text slice L task L3, hard constraint N1: the parts of a label, in order of part_start, with the gaps between them,
-- rebuild the label, and every gap holds only white space, the separators the label's rule declares (parameter
-- `separators`; the global default declares none) and the lead of the part it precedes (an affiliation segment's lead,
-- the pipe, as int_label reports it: affiliation_lead_start to affiliation_start - 1).
-- PLAINLY: the rebuild comparison is true by construction. Gaps are not stored; they are read from the label itself, so
-- gaps + part texts equal the label whenever the parts do not overlap and each text is what the label holds at its
-- positions (and those two are tested directly by int_label_part_cuts). The only check here that can fail on its own is
-- the gap check: a part that drops characters leaves them in a gap, which then holds more than separators. The macro
-- label_part_rebuild_problems does the work; tests/int_label_part_rebuild_cases.sql runs it on invented parts, including
-- one that drops characters. Two different cuts of one label can both pass: a cut in the wrong place is not seen.
-- Severity: warns on any row (controller ruling 4), fails above baseline_max.int_label_part_rebuild, measured 0 after L2
-- fix round 1 (patterns on the core text); it was 19 before (7 held numbers eaten by a pattern group, an eaten " 10", 11
-- marker cases). A rise is a part that drops text.
-- Text slice L task L7: the query is now the macro label_part_rebuild_all (macros/name_constraint.sql), shared with the
-- constraint model int_text_name_constraint, so N1 is defined once.
{{ config(severity='error', warn_if='>0', error_if='>' ~ var('baseline_max')['int_label_part_rebuild']) }}
{{ label_part_rebuild_all() }}
