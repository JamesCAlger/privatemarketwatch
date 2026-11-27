-- Text slice L task L3: the label_split rule ids, ciks, formats and dates as loaded. Read-only.
select rule_id || ' ' || cik || ' ' || json_extract_string(parameter, '$.format') || ' ' || coalesce(valid_from::varchar, '') || ' ' || coalesce(valid_to::varchar, '') as r from stg_reading_rule where action = 'label_split' order by cik, valid_from
