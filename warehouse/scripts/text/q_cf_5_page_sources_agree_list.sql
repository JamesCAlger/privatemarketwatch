-- Final fix wave (ruling 46): every page_sources_agree_production_differs row of cmp_class (named old_wrong before), for
-- docs/c11_page_sources_agree_production_differs.csv (through scripts/text/l8_export_list.py). The cause means exactly that: two printed
-- sources (heading and cell) agree on the category, production's asset category differs, and no earlier cause took the row. It does not say
-- which side is right. Columns k2_result and k2_reason add the class constraint K2 on the row (equity with floating terms): a K2 failure means
-- the numbers on the row look like debt.
select c.cik, c.report_date, c.accession, c.context_id, c.field, c.result, c.value_here, c.value_production, c.category, c.category_status,
    c.category_source, c.category_text, c.instrument_type, c.issuer_kind_from, c.asset_category_here, c.production_asset_category,
    c.production_exposure_type, c.tests_matched, k.result as k2_result, k.reason as k2_reason
from cmp_class c
left join int_text_class_constraint k on k.accession = c.accession and k.context_id = c.context_id and k.constraint_name = 'K2'
where c.cause = 'page_sources_agree_production_differs'
order by c.cik, c.accession, c.context_id, c.field
