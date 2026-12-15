-- Slice 6 close (2026-12-15): after the owner's R1a signature. Pending findings per rule key, the principal fields that name the
-- rule in the observation table, and the ledger count. Read-only.
select 'pending ' || rule_key as what, cast(sum(positions) as varchar) as n from main.int_owner_rule_pending_finding group by 1
union all
select 'observation fields by rule R1a: ' || field || ' ' || coalesce(status, '-'), cast(count(*) as varchar)
from main.int_observation_field where rule_id like '%R1a%' group by 1
union all
select 'ledger findings', cast(count(*) as varchar) from main.ledger_finding
order by 1
