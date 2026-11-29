-- L11 fix round 1: read findings before (snapshot of 31c565f8) and after, the ids that differ (gone, new, or a changed position count).
with b as (select finding_id, cik, constraint_name, positions from read_parquet('../scratch/2026-11-29_l11f/int_text_name_finding_before.parquet'))
, a as (select finding_id, cik, constraint_name, positions from int_text_name_finding)
select coalesce(a.finding_id, b.finding_id) as finding_id, right(coalesce(a.cik, b.cik),4) as cik, coalesce(a.constraint_name, b.constraint_name) as k
    , b.positions as old, a.positions as new
from a full join b using (finding_id)
where a.positions is distinct from b.positions
union all select 'count', '', '', (select count(*) from b), (select count(*) from a)
order by 2, 3, 1
