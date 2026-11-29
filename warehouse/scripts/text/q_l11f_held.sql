-- L11 fix round 1: held rows per constraint and fund, before (snapshot of 31c565f8) and after.
with b as (select cik, constraint_name, count(*) n from read_parquet('../scratch/2026-11-29_l11f/int_text_name_held_before.parquet') group by 1, 2)
, a as (select cik, constraint_name, count(*) n from int_text_name_held group by 1, 2)
select right(coalesce(a.cik, b.cik),4) as cik, coalesce(a.constraint_name, b.constraint_name) as constraint_name, b.n as old, a.n as new
from a full join b using (cik, constraint_name) where a.n is distinct from b.n
union all select 'all', 'total', (select count(*) from read_parquet('../scratch/2026-11-29_l11f/int_text_name_held_before.parquet')), (select count(*) from int_text_name_held)
order by 1, 2
