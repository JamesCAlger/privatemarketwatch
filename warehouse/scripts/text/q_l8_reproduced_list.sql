-- Text slice L task L8 (2026-11-28): the name corrections the page-led read REPRODUCES (no_op reproduced_by_read: the corrected value
-- agrees with the read value, macro name_difference = agree). One row per correction target. Reproduction is consistency, not a reason to
-- retire a correction (final fix wave, F4; this file was q_l8_retirable_list.sql): read_grade and read_status say what the read value rests
-- on. checked/agree = the page and the label agree (49 on 2026-11-28); untested/differ = the page value where the label differs, and
-- untested/page_only = a page value with no label part (500 together). Every page rule is graded untested. Production still applies these.
-- The correction ids are the stores' own (stg_correction.correction_id). Read-only. Written to docs/l8_reproduced_name_corrections.csv.
select a.correction_id, a.store, a.cik, a.field, a.accession, a.context_id, a.key_resolution, a.target_count
    , n.read_source, r.grade as read_grade, r.status as read_status, a.value_before as read_value, a.value_after as corrected_value
from int_correction_application a
join int_correction_name n on n.correction_id = a.correction_id and n.accession = a.accession and n.context_id = a.context_id
left join int_text_name_read r on r.accession = a.accession and r.context_id = a.context_id and r.part = n.field_row and r.level is null
where a.step = 'text' and a.outcome = 'no_op' and a.reason = 'reproduced_by_read'
order by a.cik, a.field, a.store, a.correction_id
