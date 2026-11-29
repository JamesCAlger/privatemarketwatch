-- L11: cmp_name counts per fund, field and cause (or result), for the baseline copy and the current build, only where they differ
with now as (select cik, field, coalesce(cause, result) as k, count(*) as n from cmp_name group by 1, 2, 3)
select * from now order by 1, 2, 3
