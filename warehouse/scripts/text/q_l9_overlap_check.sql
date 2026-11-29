-- L9: tests holding together on one row, by the pair of tests (after the loose keeps_label fix).
select field, tests_matched, count(*) as n from cmp_name where tests_matched like '%,%' group by 1, 2 order by 3 desc;
