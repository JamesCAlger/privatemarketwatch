-- L11 part B: the not_yet_explained cmp_name rows among the 60 positions placed after corrections, with both values.
select right(c.cik,4) as cik, c.report_date, c.field, c.value_new, c.value_production, left(c.label_value, 60) as label_value
from cmp_name c join int_name_corrected_page_cell p using (accession, context_id)
where c.cause = 'not_yet_explained'
