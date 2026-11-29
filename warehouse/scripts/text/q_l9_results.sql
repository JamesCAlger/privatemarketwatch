-- L9: results per fund and field (cmp_name, published basis).
select cik, field, count(*) as n,
  count(*) filter (where result = 'equal') as equal,
  count(*) filter (where result = 'differ') as differ,
  count(*) filter (where result = 'empty_here') as empty_here,
  count(*) filter (where result = 'empty_in_production') as empty_in_production,
  count(*) filter (where result = 'both_empty') as both_empty
from cmp_name group by 1, 2 order by 1, 2;
