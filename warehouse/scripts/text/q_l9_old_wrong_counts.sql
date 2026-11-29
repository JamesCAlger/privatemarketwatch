-- L9: old_wrong by fund, field, result and pattern.
select cik, field, result, old_wrong_pattern, count(*) as n from cmp_name where cause = 'old_wrong' group by 1,2,3,4 order by 1,2,3,4;
