-- Slice 6 S7/S8 (2026-12-15): the ledger per source: findings, md5 of the sorted ids, md5 of the sorted ids with their seen; then
-- one line for all. Run before and after the task (the before run on the copy of the database taken at the start). Read-only.
select "check", count(*) as findings
    , md5(string_agg(finding_id, ',' order by finding_id)) as ids_md5
    , md5(string_agg(finding_id || '=' || coalesce(seen, ''), ',' order by finding_id)) as ids_seen_md5
from main.ledger_finding
group by 1
union all
select '(all)', count(*), md5(string_agg(finding_id, ',' order by finding_id))
    , md5(string_agg(finding_id || '=' || coalesce(seen, ''), ',' order by finding_id))
from main.ledger_finding
order by 1
