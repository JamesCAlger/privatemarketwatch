-- L9 fix round: production rows in the comparison quarters that are not in the comparison (production on one side only), per fund.
select c.cik, count(*) as production_only_published from cmp_row_set c where c.basis = 'published' and c.side = 'production_only' group by 1 order by 1;
