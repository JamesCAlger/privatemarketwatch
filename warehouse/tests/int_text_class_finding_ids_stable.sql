-- Text slice C task C4: THIS TEST IS STRUCTURAL. A class finding id is a function of its group key alone: the first 16 hex characters of
-- md5(cik | constraint_name | against_rule_key | held_rule_key), recomputed here; an id used for two groups, or two ids for one group,
-- fail. The rule keys hash the rule's fund, source, text key, dates and, since ruling 20, its mapped values and condition (macro class_text_rule_key), not its id or evidence. Ceiling 0, error.
-- That the ids are the same across two builds is shown by the CI fixture (step 8, ci/run_fixture_build.py).
select finding_id, 'id is not md5 of its key' as problem
from {{ ref('int_text_class_finding') }}
where finding_id <> left(md5(cik || '|' || constraint_name || '|' || against_rule_key || '|' || held_rule_key), 16)
union all
select finding_id, 'id used for two groups'
from {{ ref('int_text_class_finding') }} group by finding_id having count(*) > 1
union all
select cik || constraint_name || against_rule_key || held_rule_key, 'two ids for one group'
from {{ ref('int_text_class_finding') }}
group by cik, constraint_name, against_rule_key, held_rule_key having count(distinct finding_id) > 1
