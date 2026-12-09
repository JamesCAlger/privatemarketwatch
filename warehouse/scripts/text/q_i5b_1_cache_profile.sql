-- Slice I task I5b: production's company cache (data/output/company_gics_cache.csv, read only) as the file holds it: rows,
-- distinct keys, keys held more than once, rows per source, rows whose sub-industry is not in the GICS seed. Read only.
with c as (
    select * from read_csv('../data/output/company_gics_cache.csv', header = true, all_varchar = true)
)
select 'rows' as measure, null as source, count(*) as n from c
union all select 'distinct_keys', null, count(distinct company_name_norm) from c
union all select 'keys_held_more_than_once', null, count(*) from (
    select company_name_norm from c group by 1 having count(*) > 1)
union all select 'null_or_empty_key', null, count(*) from c where coalesce(company_name_norm, '') = ''
union all select 'rows_by_source', source, count(*) from c group by source
union all select 'rows_not_in_gics_seed', gics_sub_industry, count(*) from c
    where gics_sub_industry not in (select sub_industry from main.gics_hierarchy) group by gics_sub_industry
order by 1, 3 desc
