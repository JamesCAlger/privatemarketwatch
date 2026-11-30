-- C10: the instrument_type corrections the read's roll-up does not reproduce (exploration, before the build): the read's own fields beside the correction.
select a.correction_id, a.store, a.cik, a.report_date, a.context_id, a.key_resolution, a.kind, c.value as corr_value, c.reason as corr_reason
    , p.category, p.lien, p.instrument_type, p.instrument_type_status, p.issuer_kind, p.read_by, p.prod_instrument_type, p.prod_lien_position
from int_correction_application a join stg_correction c on c.correction_id = a.correction_id
join int_class_position p on p.accession = a.accession and p.context_id = a.context_id
where a.field = 'instrument_type' and coalesce(nullif(trim(c.value), ''), '(empty)') is distinct from p.prod_instrument_type
