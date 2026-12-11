-- Slice I task I7: every not_yet_explained row of cmp_industry (docs/i7_not_yet_explained.csv, written through
-- scripts/text/l8_export_list.py), with the columns that show why no cause holds.
select cik, report_date, accession, context_id, field, status, value_here, value_production, production_industry, production_sub_industry,
    production_gics_path, production_gics_path_basis, production_text_sub_industries, production_text_issuers, gics_status, draft_source,
    company_status, company_gics_source, read_status
from main.cmp_industry
where cause = 'not_yet_explained'
order by cik, field, report_date, accession, context_id
