-- L9: every not_yet_explained row of cmp_name (docs/l9_not_yet_explained.csv).
select cik, report_date, accession, context_id, field, result, value_new, value_production, value_read, source_read, page_value, label_value,
       label_outcome, label_unparsed_reason, tests_matched
from cmp_name where cause = 'not_yet_explained' order by cik, field, accession, context_id;
