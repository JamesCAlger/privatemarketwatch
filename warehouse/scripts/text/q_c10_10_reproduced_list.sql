-- Text slice C task C10 (2026-11-29): the class corrections the read's roll-up REPRODUCES (no_op reproduced_by_read) and the two withdrawals of an
-- empty type (no_op already_absent). One row per correction target. Reproduction is consistency between this layer's read, rolled up, and the
-- correction production already applied: not evidence that either is right. The read's own fields (category, lien, instrument type, issuer kind)
-- sit beside the rolled-up value. Production still applies these corrections. Read-only. Written to docs/c10_reproduced_class_corrections.csv.
select a.correction_id, a.store, a.cik, a.field, a.accession, a.context_id, a.report_date, a.key_resolution, a.outcome, coalesce(a.reason, '') as reason
    , c.read_by, c.read_category, c.read_lien, c.read_instrument_type, c.read_issuer_kind, c.class_basis
    , c.value_before as rolled_up_value, c.value_after as corrected_value
from int_correction_application a
join int_correction_class c on c.correction_id = a.correction_id and c.accession = a.accession and c.context_id = a.context_id
where a.step = 'class' and a.outcome = 'no_op' and a.reason in ('reproduced_by_read', 'already_absent')
order by a.cik, a.field, a.store, a.correction_id
