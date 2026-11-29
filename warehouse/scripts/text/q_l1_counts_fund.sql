-- Text slice L task L1, 2026-11-27: int_label per fund: contexts with a label, and how many carry each located part.
-- Columns are short so the preview shows them all. Read-only.
select right(cik, 4) as fund, count(*) as labels, count(relabel_correction_id) as relab
    , count(affiliation_text) as aff, count(row_number) as rownum, count(marker_text) as mark
from int_label group by 1 order by 1
