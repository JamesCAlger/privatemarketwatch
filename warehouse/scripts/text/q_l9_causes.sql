-- L9: causes per fund and field (cmp_name), differ and empty_here rows.
select cik, field, result, cause, count(*) as n
from cmp_name where cause is not null group by 1, 2, 3, 4 order by 1, 2, 3, 4;
