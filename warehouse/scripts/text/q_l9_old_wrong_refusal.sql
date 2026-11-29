-- L9: old_wrong rows by cut_refusal of the page cell.
select cik, field, old_wrong_pattern, cut_refusal, count(*) as n from cmp_name where cause = 'old_wrong' group by 1,2,3,4 order by 1,2,3,4;
