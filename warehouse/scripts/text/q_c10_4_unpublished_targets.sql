-- C10: the class corrections whose target is not a published position (exploration): are they positions after corrections (int_row_corrected) or not?
select a.field, a.cik, a.key_resolution, a.target_role, r.accession is not null as is_position_after, r.is_published, r.scope, count(*) n
from int_correction_application a
left join int_row_corrected r on r.accession = a.accession and r.context_id = a.context_id
left join int_class_position p on p.accession = a.accession and p.context_id = a.context_id
where a.field in ('asset_category', 'instrument_type', 'lien_position', 'issuer_category', 'index_classification', 'asset_class', 'exposure_type')
  and p.accession is null
group by all order by all
