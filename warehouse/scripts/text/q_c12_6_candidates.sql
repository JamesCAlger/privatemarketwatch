-- C12 final counts, table 6: the candidates of task C9 per sign-off key (int_class_value_candidate): positions, candidate rows, and the
-- rows int_field_classed applies (applied = true). The sign-off seed class_value_rule_signed is empty, so applied must be 0.
select k.rule, count(distinct k.accession || '|' || k.context_id) as positions, count(*) as candidate_rows,
       (select count(*) from int_field_classed f where f.applied) as applied_rows_all_rules,
       (select count(*) from class_value_rule_signed) as signed_keys
from int_class_value_candidate k group by all order by 1
