-- L11: label_source rule ids (int_page_name_rule): fund, valid_from, valid_to, table signature (first 40 characters), rule id
select cik, valid_from, valid_to, left(table_signature, 40) as sig, rule_id from int_page_name_rule order by 1, 2, 4
