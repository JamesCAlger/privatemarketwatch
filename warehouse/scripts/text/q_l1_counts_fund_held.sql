-- Text slice L task L1, 2026-11-27: int_label per fund: row numbers not taken, and why. Read-only.
select right(cik, 4) as fund, count(*) filter (where row_number_shape_excluded) as shape_excl
    , count(*) filter (where row_number_held is not null) as page_held
    , count(distinct label) filter (where row_number_held is not null) as page_held_labels
    , count(*) filter (where label <> label_filed) as label_changed
from int_label group by 1 order by 1
