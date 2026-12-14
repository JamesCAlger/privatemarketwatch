-- Slice 6 S4/S5 (2026-12-14): the ledger's finding ids, for the before and after check of the S5 build. One row per
-- check: how many findings, and the md5 of the sorted id list joined by ','. Then one line for all checks. Run before the
-- build and after it: every id present before must be present after. The full sorted list is q_s5_ledger_ids_list.sql.
-- Read-only.
select "check", count(*) as findings
     , md5(string_agg(finding_id, ',' order by finding_id)) as ids_md5
from main.ledger_finding
group by all
union all
select '(all)', count(*), md5(string_agg(finding_id, ',' order by finding_id))
from main.ledger_finding
order by 1
