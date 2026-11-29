-- C0 section 7: corrections to class fields whose outcome is deferred (int_correction_application: asset_category, instrument_type, lien_position, issuer_category, index_classification, asset_class, exposure_type), by fund, store, key kind (kind and key_resolution), target role and field, with how many target a published position (the key resolves to an accession and context that is published in int_row_corrected), how many an unpublished position, and how many resolve to no row.
with d as (
  select a.correction_id, a.store, a.kind, a.key_resolution, a.target_role, a.field, a.cik, a.accession, a.context_id
  from int_correction_application a
  where a.outcome = 'deferred' and a.field in ('asset_category', 'instrument_type', 'lien_position', 'issuer_category', 'index_classification', 'asset_class', 'exposure_type')
),
p as (select accession, context_id, is_published from int_row_corrected)
select coalesce(d.cik, '(no fund)') as cik, d.store, d.kind, d.key_resolution, d.target_role, d.field, count(*) corrections,
       count(*) filter (where p.is_published) target_published, count(*) filter (where p.is_published is false) target_unpublished,
       count(*) filter (where p.accession is null) target_no_row
from d left join p on p.accession = d.accession and p.context_id = d.context_id
group by all order by 1, 2, 3, 4, 6
