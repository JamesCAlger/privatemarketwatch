-- Text slice L task L3: a label_split rule names at most 8 parts (macro label_group reads group numbers 1 to 8).
-- Ceiling 0: a ninth group would be silently left unread.
select rule_id, json_array_length(json_extract(parameter, '$.parts')) as part_count
from {{ ref('stg_reading_rule') }}
where action = 'label_split' and json_array_length(json_extract(parameter, '$.parts')) > 8
