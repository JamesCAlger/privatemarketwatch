-- Text slice C task C3: int_class_text_coverage has one row per (cik, source, text_key). Ceiling 0, error.
select cik, source, text_key, count(*) as n
from {{ ref('int_class_text_coverage') }}
group by all
having count(*) > 1
