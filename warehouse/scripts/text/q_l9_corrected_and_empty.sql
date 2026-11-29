-- L9: rows whose warehouse value comes from an applied correction, by result; and empty_in_production rows by status and source.
select 'corrected' as what, cik, field, result, count(*) as n from cmp_name where new_status = 'corrected' group by 1,2,3,4
union all
select 'empty_in_production', cik, field, new_status || '/' || coalesce(source_read, ''), count(*) from cmp_name where result = 'empty_in_production' group by 1,2,3,4
order by 1,2,3,4;
