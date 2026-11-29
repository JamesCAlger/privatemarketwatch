-- L11 fix round 1: label_split rule ids now, with the unit keys of the read's worklist that hold a covering rule.
select 'rule' as what, right(cik,4) as cik, rule_id as id, json_extract_string(parameter, '$.format') as k from stg_reading_rule where action = 'label_split'
union all select 'unit', right(cik,4), unit_key, unit_kind || ':' || key_a || ':' || key_b from int_text_name_worklist
order by 1, 2
