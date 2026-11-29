-- Text slice C task C2: no two roll-up rules of equal specificity are the best match for the same combination and target
-- field. Checked over every combination of the lists and issuer kinds (macro class_rollup_combinations, allowed or not),
-- so a tie cannot hide in a combination that no read produces today. Returns each (combination, field) with its tied
-- rules. Ceiling 0: a tie would leave the rule order of the seed to decide, which is no rule.
select m.combo_id, m.target_field, count(*) as rules_tied, string_agg(m.rule_id, ' | ' order by m.rule_id) as rule_ids
from {{ class_rollup_match(class_rollup_combinations()) }} m
where m.is_best and m.n_best > 1
group by m.combo_id, m.target_field
