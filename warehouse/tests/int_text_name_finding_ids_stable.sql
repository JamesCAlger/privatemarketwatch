-- THIS TEST IS STRUCTURAL: it recomputes the id formula and compares, so it shows the id is that function of the group's columns and
-- that ids and groups pair one to one. It is NOT the evidence that two rule rows differing only in evidence or dates share a key: that
-- evidence is the unit test int_text_name_finding_groups_by_rule_key. int_text_name_finding_keys shows no held row takes the raw rule id
-- as its key. (Fix round 1, item 5.)
-- Text slice L task L5: a finding id is a function of its group key alone, not of row order. Recomputed here from the sorted
-- distinct keys of the held rows, independently of the model's group by: the id is the first 16 hex characters of
-- md5(cik | constraint | page rule key | label rule key). Ceiling 0: an id that does not equal the recomputed one, an id used
-- for two groups, or two ids for one group. The rule keys are those of the model's own columns (page_rule_key, label_rule_key),
-- which the unit test int_text_name_finding_groups_by_rule_key shows are the same for rule rows that differ only in id.
select finding_id, 'id is not md5 of its key' as problem
from {{ ref('int_text_name_finding') }}
where finding_id <> left(md5(cik || '|' || constraint_name || '|' || page_rule_key || '|' || label_rule_key), 16)
union all
select finding_id, 'id used for two groups'
from {{ ref('int_text_name_finding') }} group by finding_id having count(*) > 1
union all
select cik || constraint_name || page_rule_key || label_rule_key, 'two ids for one group'
from {{ ref('int_text_name_finding') }}
group by cik, constraint_name, page_rule_key, label_rule_key having count(distinct finding_id) > 1
