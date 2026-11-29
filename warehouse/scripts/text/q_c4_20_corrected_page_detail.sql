-- C4: the after-corrections entry point: per fund, field and status; and the headings the read side would see if it had them
-- (int_page_heading of the same schedule above the printed row, a measurement only: which of the 60 sit under a heading a rule names)
select c.cik, c.field, c.status, c.source, count(*) n
from int_class_corrected_page c group by all order by 1, 2, 3
