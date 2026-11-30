-- C11: every not_yet_explained row of cmp_class (docs/c11_not_yet_explained.csv, through scripts/text/l8_export_list.py)
select cik, report_date, accession, context_id, field, result, value_here, value_production, category, category_status, category_source,
    category_text, lien, lien_source, instrument_type, instrument_type_status, issuer_kind_from, deciding_field, deciding_text,
    production_asset_category, production_exposure_type
from cmp_class
where cause = 'not_yet_explained'
order by cik, field, value_here, value_production, report_date, accession, context_id
