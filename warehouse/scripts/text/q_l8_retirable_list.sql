-- Text slice L task L8 (2026-11-28): the RETIRABLE name corrections: those the page-led read already reproduces (no_op
-- reproduced_by_read: the corrected value agrees with the read value, macro name_difference = agree). One row per correction target.
-- The correction ids are the stores' own (stg_correction.correction_id). Read-only.
select a.correction_id, a.store, a.cik, a.field, a.accession, a.context_id, a.key_resolution, a.target_count
    , n.read_source, a.value_before as read_value, a.value_after as corrected_value
from int_correction_application a
join int_correction_name n on n.correction_id = a.correction_id and n.accession = a.accession and n.context_id = a.context_id
where a.step = 'text' and a.outcome = 'no_op' and a.reason = 'reproduced_by_read'
order by a.cik, a.field, a.store, a.correction_id
