-- L11 part B: the corrected names of positions placed after corrections against the printed row (int_name_corrected page_value).
select right(n.cik, 4) as cik, n.report_date, n.field, n.value as corrected, n.page_value, n.differs_from_page
from int_name_corrected n
where n.page_row_found_by = 'after_corrections' and n.status = 'corrected'
order by 1, 2, 3, 4
