-- Text slice L task L7 fix round 1, item 7: the values of int_page_name_cell.instrument_origin and instrument_cut, per fund. Read-only.
select right(cik, 4) as fund, instrument_origin, instrument_cut, count(*) as n, count(instrument_text) as with_text
from int_page_name_cell group by all order by 1, 2, 3;
