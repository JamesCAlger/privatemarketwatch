-- Text slice L task L5 fix round 1 item 1: label instruments withheld (page rule has no instrument column), per fund, and how many hold a
-- cell tail, and how many of those tails equal the label's instrument. Read-only.
select right(cik, 4) as fund, count(*) as withheld, count(*) filter (where cell_tail is not null) as with_cell_tail
    , count(*) filter (where tail_equals_label) as tail_equals_label, count(*) filter (where is_published) as published
from int_text_name_withheld group by 1 order by 1
