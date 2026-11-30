-- C10: the class corrections (226 on a published position) by how int_class_position read the target: read side (int_text_class_read), the corrected page
-- entry point (corrected_page: made published by a correction), or corrected_text (read from a corrected instrument text). Exploration for the lineage ruling.
select p.read_by, a.field, a.cik, a.kind, count(*) n
from int_correction_application a
join int_class_position p on p.accession = a.accession and p.context_id = a.context_id
where a.field in ('asset_category', 'instrument_type', 'lien_position', 'issuer_category', 'index_classification', 'asset_class', 'exposure_type')
group by all order by all
