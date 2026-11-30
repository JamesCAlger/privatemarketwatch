-- DATED (final fix wave, 2026-11-30): the cause is now page_sources_agree_production_differs; this query returns 0 rows. Use q_cf_5_page_sources_agree_list.sql.
-- C11: every old_wrong row of cmp_class (docs/c11_old_wrong.csv, through scripts/text/l8_export_list.py). old_wrong means two printed
-- sources (heading and cell) agree on the category and production's asset category differs; it does not prove production wrong.
select cik, report_date, accession, context_id, field, result, value_here, value_production, category, category_status, category_source,
    category_text, instrument_type, issuer_kind_from, asset_category_here, production_asset_category, production_exposure_type, tests_matched
from cmp_class
where cause = 'old_wrong'
order by cik, accession, context_id, field
