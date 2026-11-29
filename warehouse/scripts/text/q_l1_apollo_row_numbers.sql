-- Text slice L task L1, 2026-11-27: the Apollo labels int_label reads a row number in: the 24 characters before it, the
-- number, whether the context is a published position, and the report date. Read-only.
select right(substr(l.label, 1, l.row_number_start - 1), 22) as before_number, l.row_number as num
    , l.report_date as qtr, pp.is_published as pub, length(l.label) as len
from int_label l left join int_page_position pp on pp.accession = l.accession and pp.context_id = l.context_id
where l.cik = '0001837532' and l.row_number is not null
order by 3
