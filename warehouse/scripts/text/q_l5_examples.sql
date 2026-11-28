-- Text slice L task L5: five examples per fund, part and difference kind (smallest keys). Read-only.
select right(cik, 4) as fund, part, difference_kind, kind_n, accession, context_id, substr(page_value, 1, 70) as page_value, substr(value, 1, 70) as label_value
from (
    select h.*, row_number() over (partition by cik, part, difference_kind order by accession, context_id) as rn
        , count(*) over (partition by cik, part, difference_kind) as kind_n
    from int_text_name_held h
) where rn <= 2 order by 1, 2, 3
