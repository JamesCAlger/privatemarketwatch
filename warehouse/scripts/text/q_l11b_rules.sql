select right(cik,4) as cik, rule_id, table_signature, issuer_column, instrument_column, carry, cut_separator, valid_from, valid_to, source_grade
from int_page_name_rule where cik in ('0001287750','0001837532') order by 1, valid_from
