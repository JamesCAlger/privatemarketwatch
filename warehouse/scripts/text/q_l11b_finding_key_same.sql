-- L11 part B: int_text_name_finding's page_rule_key equals the inline expression it had before macro name_page_rule_key (0 rows = same)
select f.finding_id, f.page_rule_key
from int_text_name_finding f
left join (select rule_id, left(md5(concat_ws('|', cik, table_signature, issuer_column, coalesce(instrument_column, ''), carry,
    coalesce(cut_separator, ''))), 16) as rule_key from int_page_name_rule) k on k.rule_id = f.page_rule_id
where f.page_rule_key <> case when f.page_rule_id is null then 'none' else coalesce(k.rule_key, f.page_rule_id) end
