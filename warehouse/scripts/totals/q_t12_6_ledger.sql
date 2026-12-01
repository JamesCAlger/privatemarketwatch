-- Totals slice T12, final counts: the warehouse ledger. Findings per check and fund (ledger_finding), findings per state
-- (ledger_state), decisions in the store (stg_ledger_decision), orphan decisions (ledger_orphan_decision). Read-only.
-- Run from warehouse/.
select 'finding' as part, "check" as k, cik, count(*) as n from main.ledger_finding group by all
union all
select 'finding_check_all', "check", null, count(*) from main.ledger_finding group by all
union all
select 'finding_fund_all', null, cik, count(*) from main.ledger_finding group by all
union all
select 'state', state, null, count(*) from main.ledger_state group by all
union all
select 'decisions', null, null, count(*) from main.stg_ledger_decision
union all
select 'orphans', null, null, count(*) from main.ledger_orphan_decision
order by part, k, cik
