-- Fix round 1: q_t4_16_held_by_constraint.sql run against the version 3 snapshot (scratch/2026-11-30_totals_t4/snap/*_v3.parquet, taken
-- from the build of f062ec27) instead of 5b6056eb: what version 4 moved against version 3.
-- T4: held rows of slices C (int_text_class_held) and L (int_text_name_held), and findings (int_text_class_finding,
-- int_text_name_finding), old (snapshot at 5b6056eb) -> new, per fund and constraint. Read-only. Run from warehouse/.
with ob as (select 'class_held' as k, cik, constraint_name, count(*) as n
            from read_parquet('../scratch/2026-11-30_totals_t4/snap/int_text_class_held_v3.parquet') group by all
            union all select 'name_held', cik, constraint_name, count(*)
            from read_parquet('../scratch/2026-11-30_totals_t4/snap/int_text_name_held_v3.parquet') group by all
            union all select 'class_finding', cik, constraint_name, count(*)
            from read_parquet('../scratch/2026-11-30_totals_t4/snap/int_text_class_finding_v3.parquet') group by all
            union all select 'name_finding', cik, constraint_name, count(*)
            from read_parquet('../scratch/2026-11-30_totals_t4/snap/int_text_name_finding_v3.parquet') group by all)
, na as (select 'class_held' as k, cik, constraint_name, count(*) as n from int_text_class_held group by all
         union all select 'name_held', cik, constraint_name, count(*) from int_text_name_held group by all
         union all select 'class_finding', cik, constraint_name, count(*) from int_text_class_finding group by all
         union all select 'name_finding', cik, constraint_name, count(*) from int_text_name_finding group by all)
select coalesce(o.k, a.k) as k, coalesce(o.cik, a.cik) as cik, coalesce(o.constraint_name, a.constraint_name) as constraint_name
    , coalesce(o.n, 0) as old_n, coalesce(a.n, 0) as new_n
from ob o full join na a on a.k = o.k and a.cik = o.cik and a.constraint_name = o.constraint_name
where coalesce(o.n, 0) <> coalesce(a.n, 0)
order by 1, 2, 3
