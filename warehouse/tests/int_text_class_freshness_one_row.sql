-- Text slice C task C5: one row per (cik, report_date, kind, field, key_text). Error, ceiling 0.
select cik, report_date, kind, field, key_text, count(*) as n
from {{ ref('int_text_class_freshness') }}
group by 1, 2, 3, 4, 5
having count(*) > 1
