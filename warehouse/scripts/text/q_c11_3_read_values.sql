-- C11: field, source, status combinations of the class read (published positions), and of the after-corrections entry point
select 'read' as side, field, source, status, count(*) n
from int_text_class_read where is_published group by all
union all
select 'corrected_page', field, source, status, count(*)
from int_class_corrected_page group by all
order by 1, 2, 5 desc
