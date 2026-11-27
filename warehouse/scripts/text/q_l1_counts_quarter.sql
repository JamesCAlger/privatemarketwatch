-- Text slice L task L1, 2026-11-27: int_label per fund and quarter (the filing's period end): every context with a
-- label, and how many carry an affiliation segment, a row number, a marker. Read-only.
select right(cik, 4) as fund, report_date as qtr, count(*) as labels, count(affiliation_text) as aff
    , count(row_number) as rownum, count(marker_text) as mark
from int_label group by 1, 2 order by 1, 2
