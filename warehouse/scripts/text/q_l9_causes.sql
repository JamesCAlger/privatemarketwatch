-- L9: causes per fund and field (cmp_name), differ and empty_here rows; and empty_in_production rows (no cause).
select cik, field, coalesce(cause, result) as key, result, count(*) as n
from cmp_name where cause is not null or result = 'empty_in_production' group by 1, 2, 3, 4 order by 1, 2, 3, 4;
