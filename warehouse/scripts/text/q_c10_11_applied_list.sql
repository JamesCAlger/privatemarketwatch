-- Text slice C task C10 (2026-11-29): the class corrections the read's roll-up does NOT reproduce and that are applied (outcome applied), in full, with
-- the read's own fields beside the correction's value so the owner can see WHY the read differs (a vocabulary line, a roll-up choice, an
-- undecided roll-up, the label fallback). One row per correction target. The targets not decided because they are not published positions (no_op target_not_published) are listed after, with their reason.
-- Read-only. Written to docs/c10_applied_class_corrections.csv.
select a.correction_id, a.store, a.kind, a.cik, a.field, a.accession, a.context_id, a.report_date, a.key_resolution
    , a.outcome, coalesce(a.reason, '') as reason
    , c.read_by, c.read_category, c.read_lien, c.read_instrument_type, c.read_issuer_kind, c.class_basis, c.read_status
    , b.category_source, b.category_rule_id, b.lien_status, b.instrument_type_status, b.issuer_kind_from
    , c.value_before as rolled_up_value, c.value_after as corrected_value, c.value_typed as typed_value
    , sc.value as stored_value, left(sc.reason, 400) as correction_reason
from int_correction_application a
join int_correction_class c on c.correction_id = a.correction_id and c.accession = a.accession and c.context_id = a.context_id
left join int_class_read_basis b on b.accession = a.accession and b.context_id = a.context_id
join stg_correction sc on sc.correction_id = a.correction_id
where a.step = 'class' and (a.outcome in ('applied', 'rejected', 'failed') or (a.outcome = 'no_op' and a.reason = 'target_not_published'))
order by a.outcome, a.cik, a.field, a.correction_id
