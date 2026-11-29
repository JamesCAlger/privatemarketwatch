-- Text slice L task L8: the name corrections that are not applied or reproduced (outcome rejected or failed), with the role of the context in
-- int_source_row. Read-only.
select a.correction_id, a.store, a.cik, a.field, a.accession, a.context_id, a.outcome, a.reason, s.role, s.role_rule, s.scope
    , substr(c.value, 1, 60) as corrected_value, l.label_filed
from int_correction_application a
join stg_correction c using (correction_id)
left join int_source_row s on s.accession = a.accession and s.context_id = a.context_id
left join int_label l on l.accession = a.accession and l.context_id = a.context_id
where a.field in ('issuer_name', 'instrument_description') and a.outcome in ('rejected', 'failed')
