-- Text slice C task C8: THIS TEST IS STRUCTURAL. A constraint finding id is a function of its group key alone: the first 16 hex characters of
-- md5(cik | constraint_name | category_rule_key), recomputed here; an id used for two groups, or two ids for one group, fail. The rule key
-- is the one of the class findings (a hash of the rule's fund, source, text key, dates and mapped values). Ceiling 0, error.
select finding_id, 'id is not md5 of its key' as problem
from {{ ref('int_text_class_constraint_finding') }}
where finding_id <> left(md5(cik || '|' || constraint_name || '|' || category_rule_key), 16)
union all
select finding_id, 'id used for two groups'
from {{ ref('int_text_class_constraint_finding') }} group by finding_id having count(*) > 1
union all
select cik || constraint_name || category_rule_key, 'two ids for one group'
from {{ ref('int_text_class_constraint_finding') }}
group by cik, constraint_name, category_rule_key having count(distinct finding_id) > 1
