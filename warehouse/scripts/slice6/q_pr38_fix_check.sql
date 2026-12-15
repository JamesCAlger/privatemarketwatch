-- PR 38 review fixes (2026-12-15): the ledger after the changes. Findings by state and next step, proposals pending, and the one
-- cross-filing industry finding's seen. Read-only.
select 'state ' || state || ' / next ' || next_step as what, cast(count(*) as varchar) as n from main.ledger_queue group by 1
union all
select 'proposal_pending true', cast(count(*) as varchar) from main.ledger_state where proposal_pending
union all
select 'ids md5', md5(string_agg(finding_id, ',' order by finding_id)) from main.ledger_finding
union all
select 'industry fill seen', seen from main.ledger_finding where "check" = 'int_industry_fill_other_filing_finding'
order by 1
