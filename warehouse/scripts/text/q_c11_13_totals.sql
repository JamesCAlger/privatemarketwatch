-- C11: cause totals per fund (all six fields) and over the five funds; the not-compared reasons per fund (positions, field asset_category);
-- the rows where more than one test holds, per cause given
select 'cause' as part, cause as key, cik, count(*) n from cmp_class where cause is not null group by 2, 3
union all
select 'cause', cause, 'all', count(*) from cmp_class where cause is not null group by 2
union all
select 'not_compared', not_compared, cik, count(*) from cmp_class where field = 'asset_category' and not_compared is not null group by 2, 3
union all
select 'overlap', cause, 'all', count(*) from cmp_class where contains(tests_matched, ',') group by 2
union all
select 'non_equal', 'rows', cik, count(*) from cmp_class where cause is not null group by 3
order by 1, 2, 3
