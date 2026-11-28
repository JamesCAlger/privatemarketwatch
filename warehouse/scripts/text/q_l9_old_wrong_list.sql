-- L9: every old_wrong row of cmp_name with its pattern, the label and the printed cell (docs/l9_old_wrong.csv).
select cik, report_date, accession, context_id, field, result, old_wrong_pattern, value_new, value_production, page_value, label_value,
       label_affiliation, label_row_number, issuer_new, issuer_production, cut_refusal
from cmp_name where cause = 'old_wrong' order by cik, field, old_wrong_pattern, accession, context_id;
