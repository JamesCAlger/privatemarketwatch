-- Text slice L task L6 fix round 2: the verdict of the run in the proposal models now (the real ladder over whatever seeds are loaded), with the counts behind it.
-- Used for the real-ladder checks of the baseline section 6.9: the run 2026-11-27_labels_run1 (two sibling units of one fund reach conflicts_with_accepted) and a
-- fixture run with a generic pattern (a clash with labels the fund already reads stays would_break_other_labels). Read-only.
select run_id, unit_key[1:8] as unit, verdict, page_differ_rows, broken_labels, conflicts_with
from int_text_name_proposal_verdict order by run_id, unit_key;
