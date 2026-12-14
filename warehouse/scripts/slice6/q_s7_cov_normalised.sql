-- Slice 6 S7 (2026-12-15): coverage proof for the generic tests baseline_int_field_normalised_unresolved_<field>_<reason> (the rows of
-- int_field_normalised with status unresolved, one test per field and reason). Per field and reason: the test's rows; those on a
-- published position (int_observation); those whose value is in int_unresolved_value_detail (same accession, context and field: the
-- unresolved-value finding, on the final value); those in int_owner_rule_pending_detail (same key and field); and the final status
-- class of the field in int_observation_field for the rest. covered = every row of the test is in the unresolved-value detail.
-- Read-only.
with t as (
    select accession, context_id, field, reason from main.int_field_normalised where status = 'unresolved'
)
, pub as (select accession, context_id from main.int_observation)
select t.field, t.reason, count(*) as test_rows
    , count(p.accession) as published
    , count(*) filter (where exists (select 1 from main.int_unresolved_value_detail d
                                     where d.accession = t.accession and d.context_id = t.context_id and d.field = t.field)) as in_unresolved_detail
    , count(*) filter (where exists (select 1 from main.int_owner_rule_pending_detail d
                                     where d.accession = t.accession and d.context_id = t.context_id and d.field = t.field)) as in_owner_pending
    , count(*) filter (where f.status_class = 'has_value') as final_has_value
    , count(*) filter (where f.status_class = 'absent') as final_absent
    , count(*) filter (where f.status_class = 'unresolved') as final_unresolved
    , count(*) = count(*) filter (where exists (select 1 from main.int_unresolved_value_detail d
                                     where d.accession = t.accession and d.context_id = t.context_id and d.field = t.field)) as covered
from t
left join pub p on p.accession = t.accession and p.context_id = t.context_id
left join main.int_observation_field f on f.accession = t.accession and f.context_id = t.context_id and f.field = t.field
group by 1, 2
order by 1, 2
