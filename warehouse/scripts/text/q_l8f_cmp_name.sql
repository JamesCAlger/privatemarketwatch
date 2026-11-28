-- Text slice L task L8 fix round 1: cmp_name counts per field and cause after the reason change (compare with cmp_name_max in dbt_project.yml;
-- the reason changes no value, so the counts must not move). Read-only.
select field, cause, count(*) as n from cmp_name group by all order by 1, 2
