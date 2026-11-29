-- L11 fix round 1: int_text_name_agreement summed over quarters, per fund and part, before (snapshot of 31c565f8) and after.
with b as (select cik, part, sum(compared) c, sum(agree) a, sum(compared - agree) d, 0 as nc from read_parquet('../scratch/2026-11-29_l11f/int_text_name_agreement_before.parquet') group by 1, 2)
, a as (select cik, part, sum(compared) c, sum(agree) a, sum(compared - agree) d, sum(not_compared) nc from int_text_name_agreement group by 1, 2)
select right(a.cik,4) as cik, a.part, b.c as compared_old, a.c as compared_new, b.a as agree_old, a.a as agree_new, b.d as differ_old, a.d as differ_new, a.nc as not_compared
    , round(100.0 * b.a / b.c, 2) as pct_old, round(100.0 * a.a / a.c, 2) as pct_new
from a join b using (cik, part) order by 1, 2
