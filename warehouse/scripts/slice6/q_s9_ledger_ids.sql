-- Slice 6 S9/S10b/S10c (2026-12-15): the id check of the ledger. Before: scripts/slice6/s9_ledger_ids_before.tsv (the sorted ids
-- written before the task; 479). Per source: findings before, after, ids before missing after (must be 0), ids new, md5 of the
-- sorted ids before and of the same ids after. Then one line for all. seen on the kept ids is compared with q_s7_ledger_md5.sql
-- (ids_seen_md5 per source) run before and after. Read-only.
with before as (
    select "check", finding_id from read_csv('scripts/slice6/s9_ledger_ids_before.tsv', delim = '\t', header = true,
        columns = {'check': 'varchar', 'finding_id': 'varchar'})
)
, after as (select "check", finding_id from main.ledger_finding)
, per as (
    select coalesce(a."check", x."check") as "check"
        , count(x.finding_id) as before_findings
        , count(a.finding_id) as after_findings
        , count(*) filter (where a.finding_id is null) as missing_after
        , count(*) filter (where x.finding_id is null) as new_after
        , md5(string_agg(x.finding_id, ',' order by x.finding_id)) as before_md5
        , md5(string_agg(case when x.finding_id is not null then a.finding_id end, ',' order by a.finding_id)) as kept_md5
    from after a
    full outer join before x on x.finding_id = a.finding_id
    group by 1
)
select *, before_md5 is not distinct from kept_md5 or before_findings = 0 as kept_ids_equal from per
union all
select '(all)', sum(before_findings), sum(after_findings), sum(missing_after), sum(new_after)
    , (select md5(string_agg(finding_id, ',' order by finding_id)) from before)
    , (select md5(string_agg(a.finding_id, ',' order by a.finding_id)) from after a semi join before x on x.finding_id = a.finding_id)
    , sum(missing_after) = 0
from per
order by 1
