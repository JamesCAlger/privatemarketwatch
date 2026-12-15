-- Slice 6 S2: values of int_observation_field (value not empty) that name neither a rule nor a correction, per source model and field,
-- with the statuses they carry. The pins of var observation_value_without_rule_pin are these counts. Read-only.
select source_model, field, count(*) as values_without_rule,
    string_agg(distinct coalesce(status, '(none)'), ', ' order by coalesce(status, '(none)')) as statuses
from int_observation_field
where value is not null and rule_id is null and correction_id is null
group by 1, 2
order by 1, 2
