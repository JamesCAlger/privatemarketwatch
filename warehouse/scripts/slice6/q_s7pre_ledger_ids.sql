-- Slice 6, before S7 (2026-12-15): the id check of the ledger entry of the S6 checks and the S5/S10 findings. The ids of the ledger
-- before the change are in scripts/slice6/s7pre_ledger_ids_before.tsv (q_s5_ledger_ids_list.sql run before the build; 376 ids). Per
-- source: findings before, after, ids before that are missing after (must be 0), ids new. Then one line for all. Read-only.
with before as (
    select "check", finding_id from read_csv('scripts/slice6/s7pre_ledger_ids_before.tsv', delim = '\t', header = true,
        columns = {'check': 'varchar', 'finding_id': 'varchar'})
    where finding_id like '%:%'
)

, after as (
    select "check", finding_id from main.ledger_finding
)

, per as (
    select coalesce(a."check", b."check") as "check"
        , count(b.finding_id) as before_findings
        , count(a.finding_id) as after_findings
        , count(*) filter (where a.finding_id is null) as missing_after
        , count(*) filter (where b.finding_id is null) as new_after
        , md5(string_agg(b.finding_id, ',' order by b.finding_id)) as before_md5
        , md5(string_agg(case when b.finding_id is not null then a.finding_id end, ',' order by a.finding_id)) as kept_md5
    from after a
    full outer join before b on b.finding_id = a.finding_id
    group by 1
)

select *, before_md5 is not distinct from kept_md5 or before_findings = 0 as kept_ids_equal from per
union all
select '(all)', sum(before_findings), sum(after_findings), sum(missing_after), sum(new_after), null, null
    , sum(missing_after) = 0
from per
order by 1
