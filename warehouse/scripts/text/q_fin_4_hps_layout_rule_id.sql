-- Slice I final fix wave, small fix 3: the rule id of HPS's unlabelled_open industry layout rule (block_layout, kinds industry), read
-- from the loaded readings. Run before and after the note change: the note is part of the canonical parameter.
select rule_id, cik, target, valid_from, valid_to, parameter
from stg_reading_rule
where cik = '0001838126' and target = 'block_layout' and cast(parameter as varchar) like '%unlabelled_open%'
