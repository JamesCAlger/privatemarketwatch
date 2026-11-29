-- L9: totals per field and cause (the ceilings in dbt_project.yml var cmp_name_max), and per field the result without a cause.
select field, coalesce(cause, result) as key, count(*) as n from cmp_name
where cause is not null or result = 'empty_in_production' group by 1, 2 order by 1, 2;
